#!/usr/bin/env bash
# harness-status.sh — 하네스 상태 확인(읽기 전용): 설치 여부, 백엔드, 에이전트 목록·생존, 훅 등록, 마지막 보고.
#   harness-status.sh [프로젝트 루트]   (기본: 현재 폴더)
# 아무것도 만들거나 고치지 않는다. 종료 코드: 0 설치됨 · 1 설치 안 됨(또는 훅 미등록 등 문제 있음)
ROOT="$(cd "${1:-.}" && pwd)"; H="$ROOT/.harness"; problems=0
if [ ! -f "$H/dispatch.sh" ]; then
  echo "하네스: 설치 안 됨 ($ROOT/.harness 없음)"
  echo "→ 설치하려면 하네스 반영을 요청한다(/radcns-constitution-workflow:harness). 설치 전에 목록을 보여 주고 확인받는다."; exit 1
fi
echo "하네스: 설치됨 ($H)"
export HARNESS_DIR="$H"
# shellcheck source=/dev/null
. "$H/lib/session.sh" 2>/dev/null || { echo "  ✗ lib/session.sh 를 읽지 못함"; exit 1; }
echo "백엔드: $BACKEND ${BACKEND_REASON:-} — $(sess_adapter_note)"
echo "설정:"; for f in harness.config agents.config services.config; do [ -f "$H/$f" ] && echo "  ✓ $f" || { echo "  ✗ $f 없음(.example 을 복사해 채운다)"; problems=1; }; done
echo "에이전트:"
ws="$(sess_workspace)"
if [ -z "$(agents_lines)" ]; then echo "  (agents.config 에 활성 에이전트 없음)"; fi
while IFS='|' read -r al tab _ _ _ mode _; do
  if [ "$BACKEND" = files ]; then s="(files 모드: 생존 확인 불가)"
  elif [ -n "$(sess_find "$ws" "$tab" | head -1)" ]; then sf="$(sess_find "$ws" "$tab" | head -1)"; if sess_busy "$ws" "$sf"; then s="있음·작업 중"; else s="있음·대기"; fi
  else s="없음"; [ "$al" != "$ORCH_ALIAS" ] && problems=1; fi
  printf '  %-12s %-26s %-9s %s\n' "$al" "$tab" "${mode:-claude}" "$s"
done < <(agents_lines)
echo "훅 등록(.claude/settings.json):"
python3 - "$ROOT/.claude/settings.json" <<'PY' || problems=1
import json, sys
try: h = json.load(open(sys.argv[1])).get("hooks", {})
except Exception as e: print(f"  ✗ settings.json 을 읽지 못함({e})"); sys.exit(1)
cmds = lambda ev: [x.get("command", "") for g in h.get(ev, []) for x in g.get("hooks", [])]
chk = [("Stop", "enforce-report.sh"), ("Stop", "orchestrator-inbox.sh"), ("UserPromptSubmit", "orchestrator-inbox.sh")]
bad = 0
for ev, m in chk:
    ok = any(m in c for c in cmds(ev)); print(f"  {'✓' if ok else '✗'} {ev} ← {m}"); bad += (not ok)
sys.exit(1 if bad else 0)
PY
for f in .claude/hooks/enforce-report.sh .claude/hooks/orchestrator-inbox.sh; do [ -x "$ROOT/$f" ] && echo "  ✓ $f 실행 가능" || { echo "  ✗ $f 없음 또는 실행 권한 없음"; problems=1; }; done
if [ -s "$INBOX_LOG" ]; then echo "마지막 보고: $(tail -n 1 "$INBOX_LOG" | cut -c1-140)"; else echo "마지막 보고: (아직 없음)"; fi
[ "$problems" = 0 ] && echo "→ 이상 없음" || echo "→ 위 ✗ 항목을 확인한다(선검증: bash .harness/restore.sh --preflight)"
exit "$problems"
