#!/usr/bin/env bash
# install-harness.sh — 멀티 에이전트 하네스 장치를 프로젝트에 깐다. 사용자가 하네스 반영을 요청하고 목록을 확인한 뒤에만 실행한다.
#
#   install-harness.sh [--target <프로젝트 루트>] [--dry-run] [--update] [--no-agent-defs] [--no-check]
#
#   (기본)       장치 파일을 설치한다. 이미 있는 파일은 덮어쓰지 않고 차이 줄 수만 알린다.
#   --dry-run    깔 파일 목록과 settings.json 에 생길 변화만 보여 주고 아무것도 만들지 않는다.
#   --update     내용이 다른 장치 파일을 새 버전으로 바꾼다(바꾸기 전 <파일>.bak-<날짜> 로 백업).
#   --no-agent-defs  agents.config 의 에이전트 정의(.claude/agents/*.md) 생성을 건너뛴다.
#   --no-check   끝의 프로그램 점검을 생략한다.
#
# 프로젝트 소유(이미 있으면 --update 로도 건드리지 않는다): harness.config · agents.config · services.config · progress.md ·
#   .claude/agents/*.md · tools/check-all.py. settings.json 은 병합(기존 설정 보존, 바꾸기 전 백업).
# 깔리는 곳: <루트>/.harness/ (분배·보고·복원·감시 스크립트, lib/, 설정, 규칙 사본, agents/templates/ 공통 역할 템플릿) · <루트>/.claude/hooks/ (훅 2개) ·
#   <루트>/.claude/settings.json (훅 등록·비밀 경로 deny) · <루트>/tools/check-all.py (없을 때만).
# 필요한 것: bash, python3(3.8+), perl. 세션 기동·전달은 cmux·tmux·herdr 중 안에서 돌고 있는 것, 없으면 규칙·로그 모드(files 백엔드)로 동작한다.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$(cd "$HERE/.." && pwd)"
ASSETS="$SKILL/assets"
CW="$(cd "$SKILL/../constitution-workflow" && pwd)"   # 같은 플러그인의 설계 스킬(규칙 문서·검사 러너 골격의 정본)
TARGET="$(pwd)"; DRY=0; UPDATE=0; AGENT_DEFS=1; CHECK=1
while [[ $# -gt 0 ]]; do case "$1" in
  --target) TARGET="$2"; shift 2 ;; --dry-run) DRY=1; shift ;; --update) UPDATE=1; shift ;;
  --no-agent-defs) AGENT_DEFS=0; shift ;; --no-check) CHECK=0; shift ;;
  -h|--help) sed -n '2,17p' "$0"; exit 0 ;; *) echo "알 수 없는 인자: $1" >&2; exit 1 ;; esac; done
[ -d "$TARGET" ] || { echo "❌ 대상 폴더가 없다: $TARGET" >&2; exit 1; }
[ -d "$ASSETS" ] || { echo "❌ 장치 원본이 없다: $ASSETS" >&2; exit 1; }
TARGET="$(cd "$TARGET" && pwd)"
STAMP="$(date +%Y%m%d)"
H="$TARGET/.harness"

NEW=(); SAME=(); DIFF=(); UPD=()
# put <원본> <대상> [실행권한 0|1] — 장치 파일: 없으면 복사, 같으면 건너뜀, 다르면 알림(--update 면 백업 후 교체)
put() {
  local src="$1" dst="$2" x="${3:-0}" rel="${2#$TARGET/}"
  if [ ! -e "$dst" ]; then
    NEW+=("$rel"); [ "$DRY" = 1 ] || { mkdir -p "$(dirname "$dst")"; cp "$src" "$dst"; [ "$x" = 1 ] && chmod +x "$dst"; true; }
  elif cmp -s "$src" "$dst"; then SAME+=("$rel")
  elif [ "$UPDATE" = 1 ]; then
    UPD+=("$rel"); [ "$DRY" = 1 ] || { cp -p "$dst" "$dst.bak-$STAMP"; cp "$src" "$dst"; [ "$x" = 1 ] && chmod +x "$dst"; true; }
  else DIFF+=("$rel (프로젝트 쪽 $(diff "$src" "$dst" | grep -c '^[<>]')줄 다름)"); fi
}
# own <원본> <대상> — 프로젝트 소유 파일: 없을 때만 만든다
OWN_NEW=(); OWN_KEEP=()
own() {
  local rel="${2#$TARGET/}"
  if [ -e "$2" ]; then OWN_KEEP+=("$rel"); else OWN_NEW+=("$rel"); [ "$DRY" = 1 ] || { mkdir -p "$(dirname "$2")"; cp "$1" "$2"; }; fi
}

echo "=== 하네스 설치 ==="; echo "대상: $TARGET"; [ "$DRY" = 1 ] && echo "(dry-run — 아무것도 만들지 않는다)"; echo

# 장치 파일
for f in dispatch.sh report.sh restore.sh watchdog.sh wait-report.sh; do put "$ASSETS/harness/$f" "$H/$f" 1; done
for f in session.sh session-common.sh session-cmux.sh session-tmux.sh session-herdr.sh session-files.sh; do put "$ASSETS/harness/lib/$f" "$H/lib/$f" 0; done
put "$ASSETS/harness/agents/_common-block.md" "$H/agents/_common-block.md"
put "$ASSETS/harness/agents/agent.md.tmpl" "$H/agents/agent.md.tmpl"
for f in "$ASSETS"/harness/agents/templates/*.md.tmpl; do [ -f "$f" ] && put "$f" "$H/agents/templates/$(basename "$f")"; done   # 공통 역할 템플릿(장치 파일)
for f in harness.config agents.config services.config; do put "$ASSETS/harness/$f.example" "$H/$f.example"; done
put "$ASSETS/hooks/enforce-report.sh" "$TARGET/.claude/hooks/enforce-report.sh" 1
put "$ASSETS/hooks/orchestrator-inbox.sh" "$TARGET/.claude/hooks/orchestrator-inbox.sh" 1
put "$ASSETS/hooks/secret-guard.py" "$TARGET/.claude/hooks/secret-guard.py" 1
# 규칙 사본(정본은 플러그인 — 갱신은 --update). 맨 끝 '프로젝트 규칙' 표시 줄 아래는 프로젝트 것이라 갱신본에 그대로 옮긴다(0.6.2).
RULES_TMP="$(mktemp)"; trap 'rm -f "$RULES_TMP"' EXIT
RULES_KEPT="$(python3 "$HERE/merge-rules.py" "$CW/references/harness-rules.md" "$H/RULES.md" "$ASSETS/harness/rules-known-lines.txt" "$RULES_TMP")"
put "$RULES_TMP" "$H/RULES.md"
# 프로젝트 소유 파일
for f in harness.config agents.config services.config; do own "$ASSETS/harness/$f.example" "$H/$f"; done
own "$ASSETS/harness/progress.md.tmpl" "$H/progress.md"
[ -f "$CW/scripts/check-all.py.skeleton" ] && own "$CW/scripts/check-all.py.skeleton" "$TARGET/tools/check-all.py"
if [ "$DRY" = 0 ]; then
  mkdir -p "$H/tasks" "$H/reports" "$H/logs"
  [ -e "$H/.gitignore" ] || printf 'reports/\nlogs/\n.sessions/\ntasks/\n*.bak-*\n' > "$H/.gitignore"
fi

report_list() { local t="$1"; shift; [ $# -gt 0 ] && { echo "$t ($#):"; printf '  %s\n' "$@"; }; true; }
report_list "새로 둔 장치 파일" "${NEW[@]+"${NEW[@]}"}"
[ ${#SAME[@]} -gt 0 ] && echo "이미 같은 장치 파일 ${#SAME[@]}개(건드리지 않음)"
report_list "새 버전으로 바꾼 파일(이전 것은 .bak-$STAMP)" "${UPD[@]+"${UPD[@]}"}"
if [ ${#DIFF[@]} -gt 0 ]; then
  echo; echo "⚠️  내용이 다른 장치 파일 ${#DIFF[@]}개 — 덮어쓰지 않았다(프로젝트에서 고친 것일 수 있다):"
  printf '  ≠ %s\n' "${DIFF[@]}"; echo "  새 버전으로 바꾸려면 --update(백업 후 교체)."
fi
report_list "프로젝트 소유 파일 — 새로 만듦(예시에서)" "${OWN_NEW[@]+"${OWN_NEW[@]}"}"
[ ${#OWN_KEEP[@]} -gt 0 ] && echo "프로젝트 소유 파일 ${#OWN_KEEP[@]}개는 이미 있어 건드리지 않았다"
[ "${RULES_KEPT:-0}" -gt 0 ] 2>/dev/null && echo "RULES.md 의 프로젝트 규칙 ${RULES_KEPT}줄은 '프로젝트 규칙' 표시 줄 아래에 그대로 둔다"
echo

# settings.json 병합(훅 등록 + 비밀 경로 deny)
DENY=""; DENY_BASH=0
# dry-run 이라 harness.config 가 아직 없으면 새로 만들어질 예시 값으로 보여 준다.
CFG="$H/harness.config"; [ -f "$CFG" ] || CFG="$ASSETS/harness/harness.config.example"
DENY="$(bash -c ". '$CFG' 2>/dev/null; printf '%s' \"\${DENY_PATHS:-}\"" || true)"
DENY_BASH="$(bash -c ". '$CFG' 2>/dev/null; printf '%s' \"\${DENY_BASH:-0}\"" || echo 0)"   # 키가 없는 예전 설정은 0(0.5.0 동작)
echo "--- settings.json ---"
MS=(python3 "$HERE/merge-settings.py" "$TARGET" --deny "$DENY"); [ "$DENY_BASH" = 1 ] && MS+=(--deny-bash); [ "$DRY" = 1 ] && MS+=(--dry-run)
"${MS[@]}" || { echo "⚠️  settings.json 병합 실패 — 훅이 등록되지 않았다. 위 메시지대로 고친 뒤 다시 실행한다." >&2; }
echo

# 에이전트 정의(.claude/agents/<이름>.md): agents.config 의 정의파일 열을 보고 없는 것만 템플릿에서 만든다. 공통 통신 블록은 한 곳에서 복제.
if [ "$AGENT_DEFS" = 1 ] && [ "$DRY" = 0 ] && [ -f "$H/agents.config" ]; then
  python3 - "$TARGET" "$H" <<'PY'
import re, subprocess, sys
from pathlib import Path
root, h = Path(sys.argv[1]), Path(sys.argv[2])
cfg = {}
try:
    out = subprocess.run(["bash", "-c", f". '{h}/harness.config' 2>/dev/null; for k in USER_ONLY_AREAS DOC_STATE DOC_LOG DOC_LESSONS TEST_MARK_PREFIX TEST_MARK_EMAIL_DOMAIN REVIEW_POLICY_FILE; do printf '%s=%s\\0' \"$k\" \"${{!k}}\"; done"], capture_output=True, text=True).stdout
    for kv in out.split("\0"):
        if "=" in kv: k, v = kv.split("=", 1); cfg[k] = v
except Exception: pass
common = (h / "agents" / "_common-block.md").read_text(encoding="utf-8")
tmpl = (h / "agents" / "agent.md.tmpl").read_text(encoding="utf-8")
roles = h / "agents" / "templates"   # 공통 역할 템플릿: 별칭 또는 정의파일 이름에서 -agent 를 뗀 이름으로 찾는다
made, kept = [], []
for line in (h / "agents.config").read_text(encoding="utf-8").splitlines():
    if not line.strip() or line.lstrip().startswith("#"): continue
    c = line.split("|")
    if len(c) < 3 or c[2].strip() in ("", "-"): continue
    alias, name = c[0].strip(), c[2].strip()
    dst = root / ".claude" / "agents" / f"{name}.md"
    if dst.exists(): kept.append(name); continue
    role = next((roles / f"{r}.md.tmpl" for r in (alias, name[:-6] if name.endswith("-agent") else name)
                 if (roles / f"{r}.md.tmpl").is_file()), None)
    src = role.read_text(encoding="utf-8") if role else tmpl
    block = common.replace("{{ROLE}}", alias)
    text = (src.replace("{{NAME}}", name).replace("{{DESCRIPTION}}", f"{alias} 담당 에이전트 — 역할과 담당 영역을 채운다")
            .replace("{{ROLE_TEXT}}", f"{alias} 역할. 담당 범위를 여기에 적는다.").replace("{{COMMON_BLOCK}}", block))
    for k, v in cfg.items(): text = text.replace("{{%s}}" % k, v)
    dst.parent.mkdir(parents=True, exist_ok=True); dst.write_text(text, encoding="utf-8")
    made.append(name + (f"(템플릿 {role.name})" if role else ""))
if made: print("에이전트 정의 새로 만듦: " + ", ".join(made) + "  → 역할·담당 영역을 채운다")
if kept: print("에이전트 정의 이미 있음(건드리지 않음): " + ", ".join(kept))
if not made and not kept: print("에이전트 정의: agents.config 에 정의파일이 지정된 줄이 없다")
PY
  echo
fi

# 프로그램 점검
if [ "$CHECK" = 1 ]; then
  echo "=== 필요한 프로그램 점검 ==="
  chk() { if command -v "$1" >/dev/null 2>&1; then printf '  %-10s 있음\n' "$1"; else printf '  %-10s 없음 — %s\n' "$1" "$2"; fi; }
  chk python3 "필수(훅·병합 스크립트)"; chk perl "필수(줄바꿈 평탄화·입력창 판정)"; chk claude "에이전트 세션 기동에 필요"; chk git "권장"
  found=""
  for t in cmux tmux herdr; do if command -v "$t" >/dev/null 2>&1; then printf '  %-10s 있음\n' "$t"; found="$found $t"; else printf '  %-10s 없음\n' "$t"; fi; done
  if [ -z "$found" ]; then echo "  → 터미널 도구(cmux·tmux·herdr)가 하나도 없다: 규칙·로그 모드(files 백엔드)로 남는다. 분배·보고는 파일(.harness/.sessions/)로 오가고 세션은 직접 띄운다."
  else echo "  → harness.config 의 BACKEND=auto 이면 herdr 패널 안 → cmux → tmux 순으로 지금 안에서 돌고 있는 도구를 쓴다."; fi
  echo
fi
cat <<EOF
다음 단계:
  1. $H/harness.config · agents.config · services.config 를 프로젝트 값으로 채운다(예시 주석 참고).
  2. .claude/agents/*.md 의 역할·담당 영역을 채운다.
  3. 선검증: bash .harness/restore.sh --preflight      (훅은 세션 시작 때 로드되므로 기동 전에 통과시킨다)
  4. 워커 기동: bash .harness/restore.sh                  (멱등 — 몇 번 돌려도 안전)
  5. 분배: .harness/dispatch.sh <별칭> "작업"             상태: .harness/dispatch.sh status
  6. (선택) 조용한 정지 감시: bash .harness/watchdog.sh 를 백그라운드로  공통 역할: agents.config 의 주석 줄을 풀고 이 설치를 다시 실행
EOF
