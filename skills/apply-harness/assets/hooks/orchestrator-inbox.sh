#!/usr/bin/env bash
# orchestrator-inbox.sh — 받는 쪽 훅(규칙 11 ③). 오케스트레이터 세션에서만 동작한다.
# 보고는 항상 .harness/reports/inbox.log 에 먼저 남지만 입력창 붙여넣기는 실패할 수 있다. 로그는 있는데 아무도 안 읽으면 사실상 유실이다.
# 입력 제출(UserPromptSubmit)과 턴 종료(Stop) 때 '아직 안 본' 줄(바이트 오프셋 커서 이후, 현재 작업 공간 것)을 읽어
#   UserPromptSubmit: 컨텍스트로 주입 · Stop: 있으면 1회 block 해 처리하게 한다(stop_hook_active 면 통과). 본 뒤 커서를 앞으로 보낸다.
# fail-open: 하네스 미설치 · 오케스트레이터 세션 아님 · 로그 없음 · 파싱 오류. 우회: HARNESS_INBOX_SKIP=1
[ "${HARNESS_INBOX_SKIP:-0}" = "1" ] && exit 0
EVENT="${1:-UserPromptSubmit}"
INPUT="$(cat 2>/dev/null || true)"
PROJ="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
export HARNESS_DIR="$PROJ/.harness"
[ -f "$HARNESS_DIR/lib/session.sh" ] || exit 0
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session.sh" 2>/dev/null || exit 0
[ "$(sess_my_tab 2>/dev/null)" = "$ORCH_TAB" ] || exit 0
WS="$(sess_workspace)"; [ -z "$WS" ] && exit 0
LOG="$INBOX_LOG"; CUR="$INBOX_DIR/.inbox-cursor-${WS//[^A-Za-z0-9_.-]/_}"
[ -f "$LOG" ] || exit 0
STOP_ACTIVE="$(printf '%s' "$INPUT" | python3 -c 'import sys,json
try: print("1" if json.load(sys.stdin).get("stop_hook_active") else "0")
except Exception: print("0")' 2>/dev/null)"
python3 - "$LOG" "$CUR" "$WS" "$EVENT" "${STOP_ACTIVE:-0}" <<'PY' 2>/dev/null || exit 0
import sys, os, json
log, cur, ws, event, stop_active = sys.argv[1:6]
size = os.path.getsize(log)
try: off = int(open(cur).read().strip())
except Exception:
    open(cur, "w").write(str(size)); sys.exit(0)      # 첫 실행: 과거 로그를 쏟아내지 않도록 현재 끝에서 시작
if off > size: off = 0                                # 로그 회전 → 처음부터
if off == size: sys.exit(0)
with open(log, "rb") as f: f.seek(off); chunk = f.read()
end = chunk.rfind(b"\n")
if end < 0: sys.exit(0)                               # 마지막 줄이 쓰이는 중이면 다음 번으로
chunk = chunk[:end + 1]
items = []
for raw in chunk.decode("utf-8", "replace").splitlines():
    p = raw.split("\t", 3)
    if len(p) < 4 or p[1] != ws: continue
    msg = p[3]
    if len(msg) > 1800: msg = msg[:1800] + f" …(이하 {len(p[3]) - 1800}자 생략 — 전문: grep -F '{p[0]}' .harness/reports/inbox.log)"
    items.append(f"- {p[0]} [{p[2]}] {msg}")
new_off = off + end + 1
if not items:
    open(cur, "w").write(str(new_off)); sys.exit(0)
body = (f"📬 inbox.log 에 기록된 워커 보고 {len(items)}건(입력창 전달 여부와 무관한 원본). 이미 받은 보고와 같으면 무시하고, 처음 보는 것은 반드시 처리할 것.\n" + "\n".join(items))
if event == "Stop":
    if stop_active == "1": sys.exit(0)                # 이미 1회 막았음 → 커서는 두고 다음 입력 때 다시 주입
    open(cur, "w").write(str(new_off))
    print(json.dumps({"decision": "block", "reason": body}, ensure_ascii=False))
else:
    open(cur, "w").write(str(new_off))
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "UserPromptSubmit", "additionalContext": body}}, ensure_ascii=False))
PY
exit 0
