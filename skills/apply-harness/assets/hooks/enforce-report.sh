#!/usr/bin/env bash
# enforce-report.sh — 턴 종료(Stop) 훅: 워커의 작업 턴이 .harness/report.sh 실행 없이 끝나지 못하게 한다(규칙 7·8).
#   1차(stop_hook_active=false): 미보고면 block 으로 재요청 · 2차(true): 그래도 미보고면 훅이 마지막 출력을 대신 보고하고 종료를 허용한다
#   (무한 block 방지). 보고 여부는 대화 기록의 Bash 도구 호출로만 판정한다 — 코드블록·본문에 명령을 적어 둔 것은 보고가 아니다.
# fail-open(통과): HARNESS_ENFORCE_SKIP=1 · 하네스 미설치 · 내 세션 식별 불가 · 내가 오케스트레이터 · 대화 기록 파싱 실패.
set -uo pipefail
[ "${HARNESS_ENFORCE_SKIP:-0}" = "1" ] && exit 0
INPUT="$(cat)"
PROJ="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
export HARNESS_DIR="$PROJ/.harness"
[ -f "$HARNESS_DIR/lib/session.sh" ] || exit 0
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session.sh" 2>/dev/null || exit 0
MY_TAB="$(sess_my_tab 2>/dev/null || true)"
[ -z "$MY_TAB" ] && exit 0
[ "$MY_TAB" = "$ORCH_TAB" ] && exit 0

read -r TRANSCRIPT STOP_ACTIVE < <(printf '%s' "$INPUT" | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin); print(d.get("transcript_path",""), "1" if d.get("stop_hook_active") else "0")
except Exception: print("", "0")' 2>/dev/null || echo " 0")
[ -z "$TRANSCRIPT" ] || [ ! -f "$TRANSCRIPT" ] && exit 0

PARSED="$(python3 - "$TRANSCRIPT" "$MY_TAB" 2>/dev/null <<'PY'
import json,sys,re
path,tab=sys.argv[1],sys.argv[2]
try: lines=open(path,encoding="utf-8").read().splitlines()
except Exception: print("1\t"); sys.exit(0)
turn=[]
for line in reversed(lines):
    line=line.strip()
    if not line: continue
    try: o=json.loads(line)
    except Exception: continue
    msg=o.get("message",{}) or {}
    if o.get("type")=="user":
        c=msg.get("content")
        if not (isinstance(c,list) and any(isinstance(b,dict) and b.get("type")=="tool_result" for b in c)): break
    turn.append(o)
turn.reverse()
reported=False; texts=[]; had_tool=False
for o in turn:
    if o.get("type")!="assistant": continue
    for b in (o.get("message",{}) or {}).get("content") or []:
        if not isinstance(b,dict): continue
        if b.get("type")=="tool_use":
            had_tool=True
            if b.get("name")=="Bash" and "report.sh" in ((b.get("input") or {}).get("command","")): reported=True
        elif b.get("type")=="text":
            tx=b.get("text","").strip()
            if tx: texts.append(tx)
if reported: print("1\t"); sys.exit(0)
if not texts and not had_tool: print("0\t"); sys.exit(0)   # 기동·대기 같은 빈 턴: 보고할 것이 없다
if texts: msg=f"[{tab} 자동보고] "+re.sub(r"\s+"," ",texts[-1]).strip()[:300]
else: msg=f"[{tab} 자동보고] 도구 작업은 했으나 명시 보고 누락 — 훅 자동 전송."
print("0\t"+msg.replace("\n"," "))
PY
)"
REPORTED="${PARSED%%	*}"; AUTO_MSG="${PARSED#*	}"
[ "$REPORTED" = "1" ] && exit 0
[ -z "$AUTO_MSG" ] && exit 0
if [ "$STOP_ACTIVE" = "1" ]; then
  [ -x "$HARNESS_DIR/report.sh" ] && HARNESS_ENFORCE_SKIP=1 bash "$HARNESS_DIR/report.sh" "$AUTO_MSG" >/dev/null 2>&1 || true
  exit 0
fi
cat <<'JSON'
{"decision":"block","reason":"이 작업 턴이 .harness/report.sh 실행 없이 종료되려 합니다. 말로 설명하지 말고 Bash 도구로 `.harness/report.sh --stdin <<'EOF'` 형식(본문 = 실제 결과)을 실제 실행하세요. 명령을 텍스트로 적어 두는 것은 보고가 아닙니다. 다시 미보고로 끝나면 훅이 마지막 출력을 대신 전송합니다(요약이 부정확할 수 있음). 우회: HARNESS_ENFORCE_SKIP=1(권장 안 함)."}
JSON
exit 0
