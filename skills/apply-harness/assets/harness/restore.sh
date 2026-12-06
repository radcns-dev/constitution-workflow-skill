#!/usr/bin/env bash
# restore.sh — 설정을 읽어 에이전트 세션과 서비스를 멱등하게 기동한다(규칙 30~32). 몇 번을 돌려도 안전하다:
#   같은 이름의 세션이 이미 있으면 재사용하고, claude 가 이미 떠 있으면 건너뛴다. 주석 처리한 항목은 복원 대상이 아니다.
#
#   restore.sh [--preflight] [--dry-run] [--agents-only] [--services-only] [별칭 ...]
#   --preflight  기동 없이 선검증만(설정 파일·훅 구문·settings.json·훅 등록). 실패하면 종료 1.
#   --dry-run    무엇을 할지만 출력
# 훅은 세션 시작 때 로드되므로 기동 전에 고쳐 둔다. 선검증이 실패하면 기동하지 않는다.
# 재개 때는 오케스트레이터만 직전 대화를 이어받고(claude --continue) 워커는 새로 기동한다(규칙 31).
set -eo pipefail
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session.sh"
PREFLIGHT=0; DRY=0; DO_AGENTS=1; DO_SVC=1; ONLY=()
for a in "$@"; do case "$a" in
  --preflight) PREFLIGHT=1 ;; --dry-run) DRY=1 ;; --agents-only) DO_SVC=0 ;; --services-only) DO_AGENTS=0 ;;
  *) ONLY+=("$a") ;; esac; done

problems=0
bad() { echo "  ✗ $*"; problems=$((problems+1)); }
good() { echo "  ✓ $*"; }

preflight() {
  echo "=== 선검증 ==="
  for f in harness.config agents.config services.config; do
    [ -f "$HARNESS_DIR/$f" ] && good "$f 있음" || bad "$f 없음 (.example 을 복사해 채운다)"
  done
  bash -n "$HARNESS_DIR/harness.config" 2>/dev/null && good "harness.config 구문" || bad "harness.config 구문 오류"
  local n; n="$(agents_lines | awk -F'|' 'NF<6' | wc -l | tr -d ' ')"
  [ "$n" = 0 ] && good "agents.config 열 수(6열 이상)" || bad "agents.config 에 열이 모자란 줄 ${n}개"
  [ -n "$(agents_lines | awk -F'|' -v o="$ORCH_ALIAS" '$1==o')" ] && good "오케스트레이터 줄($ORCH_ALIAS) 있음" || bad "agents.config 에 오케스트레이터 줄($ORCH_ALIAS) 없음"
  local dup; dup="$(agents_lines | awk -F'|' '{print $2}' | sort | uniq -d | tr '\n' ' ')"
  [ -z "$dup" ] && good "세션 이름 중복 없음" || bad "세션 이름 중복: $dup"
  for f in "$HARNESS_DIR"/*.sh "$HARNESS_DIR"/lib/*.sh "$PROJECT_DIR"/.claude/hooks/enforce-report.sh "$PROJECT_DIR"/.claude/hooks/orchestrator-inbox.sh; do
    [ -f "$f" ] || { bad "없음: ${f#$PROJECT_DIR/}"; continue; }
    bash -n "$f" 2>/dev/null && good "구문 ok ${f#$PROJECT_DIR/}" || bad "구문 오류 ${f#$PROJECT_DIR/}"
  done
  python3 - "$PROJECT_DIR/.claude/settings.json" <<'PY' && good "settings.json 에 훅 등록(Stop 2 + UserPromptSubmit 1)" || bad "settings.json 훅 등록 누락·JSON 오류"
import json,sys
d=json.load(open(sys.argv[1])); h=d["hooks"]
cmds=lambda ev:[x.get("command","") for g in h.get(ev,[]) for x in g.get("hooks",[])]
assert any("enforce-report.sh" in c for c in cmds("Stop")) and any("orchestrator-inbox.sh" in c for c in cmds("Stop")) and any("orchestrator-inbox.sh" in c for c in cmds("UserPromptSubmit"))
PY
  for t in python3 perl; do command -v $t >/dev/null && good "$t 있음" || bad "$t 없음(훅·어댑터가 쓴다)"; done
  echo; sess_adapter_note
  [ "$problems" = 0 ] && { echo "✅ 선검증 통과"; return 0; } || { echo "❌ 선검증 실패 ${problems}건 — 기동하지 않는다"; return 1; }
}
preflight || exit 1
[ "$PREFLIGHT" = 1 ] && exit 0

run() { if [ "$DRY" = 1 ]; then echo "  [dry-run] $*"; else "$@"; fi; }
WS="$(sess_workspace)"; [ -z "$WS" ] && { echo "✗ 작업 공간 식별 실패" >&2; exit 3; }
wanted() { [ ${#ONLY[@]} -eq 0 ] && return 0; local x; for x in "${ONLY[@]}"; do [ "$x" = "$1" ] && return 0; done; return 1; }

claude_cmd() {   # claude_cmd <별칭> → 기동 명령
  local al="$1" def model effort extra cmd
  def="$(agent_field "$al" 3)"; model="$(agent_field "$al" 4)"; effort="$(agent_field "$al" 5)"; extra="$(agent_field "$al" 7)"
  cmd=""
  [ -f "$PROJECT_DIR/$ENV_FILE" ] && cmd="set -a && . ./$ENV_FILE && set +a && "
  cmd="${cmd}$CLAUDE_BIN"
  [ "$al" = "$ORCH_ALIAS" ] && [ "${RESUME_ORCH:-0}" = 1 ] && cmd="$cmd --continue"
  [ -n "$def" ] && [ "$def" != "-" ] && cmd="$cmd --agent $def"
  [ -n "$model" ] && cmd="$cmd --model $model"
  [ -n "$CLAUDE_EXTRA_ARGS" ] && cmd="$cmd $CLAUDE_EXTRA_ARGS"
  [ -n "$extra" ] && cmd="$cmd $extra"
  [ -n "$effort" ] && cmd="$cmd --settings '{\"effortLevel\":\"$effort\"}'"
  printf '%s' "$cmd"
}

if [ "$DO_AGENTS" = 1 ]; then
  echo "=== 에이전트 ==="
  while IFS='|' read -r al tab def model effort mode extra; do
    wanted "$al" || continue
    # 오케스트레이터는 지금 이 세션이다 — 만들지 않는다.
    [ "$al" = "$ORCH_ALIAS" ] && { echo "  – $al ($tab) 오케스트레이터는 현재 세션 — 건너뜀"; continue; }
    sf="$(sess_find "$WS" "$tab" | head -1)"
    if [ -n "$sf" ] && [ "${FORCE_RESTART:-0}" != 1 ]; then echo "  – $al ($tab) 이미 있음 — 재사용(건너뜀)"; continue; fi
    if [ "$mode" = "tab-only" ]; then
      echo "  ▫ $al ($tab) 탭만 생성 — CLI 는 사용자가 직접 띄운다"
      run sess_spawn "$WS" "$tab" "$PROJECT_DIR" ""; continue
    fi
    c="$(claude_cmd "$al")"
    echo "  ✓ $al ($tab) 기동: $c"
    run sess_spawn "$WS" "$tab" "$PROJECT_DIR" "$c"
  done < <(agents_lines)
fi
if [ "$DO_SVC" = 1 ]; then
  echo "=== 서비스 ==="
  for n in $(grep -vE '^\s*(#|$)' "$HARNESS_DIR/services.config" 2>/dev/null | awk -F'|' '{print $1}'); do
    wanted "$n" || continue
    run bash "$HARNESS_DIR/dispatch.sh" start "$n"
  done
fi
echo; echo "다음: .harness/dispatch.sh status   (서비스는 기동 뒤 health 로 새 코드가 도는지 확인)"
