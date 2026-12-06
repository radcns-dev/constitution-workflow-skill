#!/usr/bin/env bash
# report.sh — 워커가 오케스트레이터에게 보고한다. 보고는 이 스크립트로만(규칙 7~11).
#
#   .harness/report.sh "[역할 완료] 결과 요약"
#   .harness/report.sh --stdin <<'EOF'      ← 본문에 따옴표·백슬래시·백틱이 있으면 이쪽(규칙 9)
#   …본문…
#   EOF
#
# 순서: 영속 로그에 먼저 기록 → 수신처(오케스트레이터 세션) 찾기 → 송신 락 → 수신자가 일하는 중이면 붙이지 않고 종료
#       (턴이 끝날 때 받는 쪽 훅이 로그에서 주입한다) → 입력창이 빌 때까지 대기 → 전달·제출 확인.
# 종료 코드: 0 성공 · 1 인자 없음 · 2 수신처 못 찾음 · 3 작업 공간 식별 실패 · 4 자기 자신에게 보고 · 5 수신처 모호
#            7 작업 공간 격리 위반 · 8 제출 미확인 · 9 입력창 사용 중/락 대기 초과(로그에는 있음)
set -eo pipefail
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session.sh"

WORKSPACE=""; EXPLICIT=""; ARGS=()
for a in "$@"; do
  if [[ "$a" == --workspace=* ]]; then WORKSPACE="${a#--workspace=}"; EXPLICIT="$WORKSPACE"; else ARGS+=("$a"); fi
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

# 작업 공간 격리(규칙 3): 지금 세션의 작업 공간과 다른 곳을 지정하면 거부한다.
CUR_WS="$(sess_workspace)"
if [ -n "$EXPLICIT" ] && [ -n "$CUR_WS" ] && [ "$EXPLICIT" != "$CUR_WS" ]; then
  echo "✗ 작업 공간 격리 위반: 현재=$CUR_WS, 요청=$EXPLICIT — 다른 프로젝트로 보고하지 않는다." >&2; exit 7
fi
[ -z "$WORKSPACE" ] && WORKSPACE="$CUR_WS"
[ -z "$WORKSPACE" ] && { echo "✗ 작업 공간을 식별할 수 없다." >&2; exit 3; }

MESSAGE=""
if [ "${1:-}" = "--stdin" ] || [ "${1:-}" = "-" ]; then MESSAGE="$(cat)"
elif [ $# -ge 1 ] && [ -n "$1" ]; then MESSAGE="$1"
elif [ ! -t 0 ]; then MESSAGE="$(cat)"; fi
if [ -z "$MESSAGE" ]; then
  echo "사용법: report.sh \"<본문>\"   또는   report.sh --stdin <<'EOF' … EOF" >&2; exit 1
fi
# 인용이 깨진 호출이 셸 변수 덤프를 본문에 섞어 보내는 사고를 막는다(경고 + 절단. 보고를 잃는 쪽이 더 나쁘다).
if printf '%s' "$MESSAGE" | grep -qE 'ZSH_EXECUTION_STRING=|integer 10 readonly |array readonly |tied [a-z]+path '; then
  echo "⚠️  본문에 셸 파라미터 덤프 흔적 — 인용이 깨진 호출로 보인다. 앞부분만 보낸다. 다음부터 --stdin 을 쓴다." >&2
  MESSAGE="$(printf '%s' "$MESSAGE" | head -c 1500) …[셸 덤프 오염 감지로 절단됨]"
elif [ ${#MESSAGE} -gt 12000 ]; then
  MESSAGE="$(printf '%s' "$MESSAGE" | head -c 12000) …[길이 초과로 절단됨]"
fi

# ── 영속 기록을 맨 먼저(규칙 10): 수신처 탐색·전송의 성패와 무관하게 모든 보고가 한 줄 남는다 ──
set +e
mkdir -p "$INBOX_DIR" 2>/dev/null
SENDER="$(sess_my_tab)"; [ -z "$SENDER" ] && SENDER="unknown"
harness_log_line "$WORKSPACE" "$SENDER" "$MESSAGE" >> "$INBOX_LOG" 2>/dev/null
set -e
fail() {   # fail <코드> <사유>
  harness_log_line "$WORKSPACE" "report.sh" "[전달 실패 exit $1: $2] 위 줄(발신 $SENDER)의 보고가 오케스트레이터에 전달되지 않았다 — 수동 확인 필요" >> "$INBOX_LOG" 2>/dev/null || true
  echo "‼️ [report.sh] 보고 전달 실패(exit $1): $2 — 본문은 $INBOX_LOG 에 있다." >&2; exit "$1"
}

# ── 수신처: 오케스트레이터 세션(정확히 하나) ──
CANDS="$(sess_find "$WORKSPACE" "$ORCH_TAB" | sort -u)"
N="$(printf '%s\n' "$CANDS" | grep -c . || true)"
[ "$N" -eq 0 ] && fail 2 "오케스트레이터 세션 '$ORCH_TAB' 을 찾지 못함"
[ "$N" -gt 1 ] && fail 5 "오케스트레이터 후보 ${N}개(모호) — 같은 이름의 탭이 둘 이상"
ORCH="$(printf '%s' "$CANDS" | head -1)"
if [ -n "$SENDER" ] && [ "$SENDER" = "$ORCH_TAB" ]; then fail 4 "오케스트레이터가 자기 자신에게 보고하려 함"; fi

# ── 송신 직렬화(규칙 11 ①): 작업 공간 단위 mkdir 락 ──
LOCK="$INBOX_DIR/.report-send-${WORKSPACE//[^A-Za-z0-9_.-]/_}.lock"
got=0
for _ in $(seq 1 "$LOCK_WAIT_SEC"); do
  if mkdir "$LOCK" 2>/dev/null; then echo $$ > "$LOCK/pid"; got=1; break; fi
  lp="$(cat "$LOCK/pid" 2>/dev/null || true)"
  if [ -n "$lp" ] && ! kill -0 "$lp" 2>/dev/null; then rm -rf "$LOCK"; continue; fi
  [ -n "$(find "$LOCK" -maxdepth 0 -mmin +20 2>/dev/null)" ] && { rm -rf "$LOCK"; continue; }
  sleep 1
done
[ "$got" = 1 ] || { echo "‼️ 송신 락 대기 초과 — 붙이지 않음. 본문은 로그에 있고 받는 쪽 훅이 주입한다." >&2; exit 9; }
trap 'rm -rf "$LOCK" 2>/dev/null' EXIT

# 로그 회전: 상한을 넘으면 .1 로 보내고 이번 줄을 새 파일에 다시 남긴다(받는 쪽 훅은 크기가 줄면 커서를 0 으로 되돌린다).
if [ "$(file_size "$INBOX_LOG")" -gt $(( LOG_ROTATE_MB * 1048576 )) ]; then
  mv -f "$INBOX_LOG" "$INBOX_LOG.1" 2>/dev/null || true
  harness_log_line "$WORKSPACE" "$SENDER" "$MESSAGE" >> "$INBOX_LOG" 2>/dev/null || true
fi

# ── 수신자가 일하는 중이면 붙이지 않는다(규칙 11 ②): 사용자 입력·IME 조합과 겹쳐 문장이 조각난다.
#    일하는 수신자는 턴이 끝날 때 Stop 훅이 안 읽은 보고를 반드시 주입한다. 깨워야 할 때(쉬는 중)만 붙인다.
if [ "${REPORT_PASTE_WHEN_BUSY:-0}" != "1" ] && sess_busy "$WORKSPACE" "$ORCH"; then
  echo "✓ 오케스트레이터 작업 중 — 붙이지 않음. 본문은 $INBOX_LOG 에 있고 턴이 끝날 때 훅이 주입한다(전달 보장)."; exit 0
fi
cs=""
for w in $(seq 1 $(( INBOX_WAIT_SEC / 2 ))); do
  cs="$(sess_composer "$WORKSPACE" "$ORCH" 2>/dev/null || echo unknown)"
  [ "$cs" != "filled" ] && break
  [ "$w" -eq 1 ] && echo "  ⏳ 오케스트레이터 입력창에 글이 있음 — 비워질 때까지 대기(최대 ${INBOX_WAIT_SEC}초)" >&2
  sleep 2
done
if [ "$cs" = "filled" ]; then
  echo "‼️ 입력창이 계속 차 있어 붙이지 않음(사용자 입력 보호). 본문은 로그에 있고 훅이 다음 입력/턴 종료 때 주입한다." >&2; exit 9
fi

# 긴 보고는 분할하지 않는다(규칙 5): 전문은 파일에, 입력창에는 앞부분 + 포인터 한 통.
BODY="$MESSAGE"
if [ ${#MESSAGE} -gt "$REPORT_LIMIT" ]; then
  mkdir -p "$INBOX_DIR/long"; f="$INBOX_DIR/long/report-$(date +%Y%m%d-%H%M%S)-$$.md"; printf '%s\n' "$MESSAGE" > "$f"
  BODY="$(printf '%s' "$MESSAGE" | head -c 600) …[전문 ${#MESSAGE}자는 파일: $f]"
fi
if sess_deliver "$WORKSPACE" "$ORCH" "$BODY" "orchestrator"; then
  echo "✓ [$WORKSPACE] 오케스트레이터($ORCH)에 보고 전송+제출 확인 (기록: $INBOX_LOG)"
else
  echo "‼️ 제출 미확인 — 재전송하지 않는다(중복 방지). 본문은 로그에 있다. 필요하면 수신 화면을 확인한다." >&2; exit 8
fi
