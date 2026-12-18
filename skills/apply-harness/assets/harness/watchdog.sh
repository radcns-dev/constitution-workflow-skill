#!/usr/bin/env bash
# watchdog.sh — 조용한 정지 감시(규칙 43). 오케스트레이터가 필요할 때 백그라운드로 띄운다.
#
#   bash .harness/watchdog.sh &          (또는 에이전트 도구의 백그라운드 실행)
#   bash .harness/watchdog.sh --once     한 번만 확인하고 끝낸다(시험용)
#
# 하는 일: WATCHDOG_CHECK_SEC 마다 보고 로그(inbox.log)를 본다. 워커가 아닌 줄(감시 자신, report.sh 의 전달 실패 줄)은
#   보고로 치지 않는다. 마지막 워커 보고 뒤 WATCHDOG_IDLE_SEC 동안 새 보고가 없고 살아 있는 워커가 있으면
#   오케스트레이터에게만 알린다: 보고 로그에 발신 "watchdog" 으로 한 줄 남기고, 오케스트레이터가 쉬는 중이고
#   입력창이 비어 있을 때만 그 세션에 같은 문장을 전달한다(일하는 중이면 턴이 끝날 때 수신 주입 훅이 로그에서 읽는다).
# 하지 않는 일: 워커에게 지시·전달하지 않는다(분배는 오케스트레이터만, 규칙 1). 세션을 만들거나 닫지 않는다.
# 알림 간격: 연속 알림마다 두 배(최대 IDLE 의 8배). 워커 보고가 다시 오면 처음 간격으로 돌아간다.
#   알림이 WATCHDOG_MAX_PINGS 번이면 끝낸다. 터미널 도구 명령은 부르지 않고 세션 어댑터 함수(sess_*)만 쓴다.
set -o pipefail
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session.sh"
ONCE=0; [ "${1:-}" = "--once" ] && ONCE=1
IDLE="${WATCHDOG_IDLE_SEC:-900}"; CHECK="${WATCHDOG_CHECK_SEC:-120}"; MAX="${WATCHDOG_MAX_PINGS:-40}"
WS="$(sess_workspace)"
[ -z "$WS" ] && { echo "✗ 작업 공간을 식별할 수 없다 — 감시하지 않는다." >&2; exit 3; }
mkdir -p "$INBOX_DIR"

# 감시는 하나만: 작업 공간 단위 mkdir 락(죽은 pid 면 치운다)
LOCK="$INBOX_DIR/.watchdog-${WS//[^A-Za-z0-9_.-]/_}.lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  lp="$(cat "$LOCK/pid" 2>/dev/null || true)"
  if [ -n "$lp" ] && kill -0 "$lp" 2>/dev/null; then echo "이미 감시 중(pid $lp) — 새로 띄우지 않는다."; exit 0; fi
  rm -rf "$LOCK"; mkdir "$LOCK" 2>/dev/null || { echo "✗ 감시 락을 잡지 못함" >&2; exit 1; }
fi
echo $$ > "$LOCK/pid"
trap 'rm -rf "$LOCK" 2>/dev/null' EXIT

now() { date +%s; }
lines_of() { [ -f "$INBOX_LOG" ] && wc -l < "$INBOX_LOG" | tr -d ' ' || echo 0; }
# 줄 범위(시작 다음 줄부터) 안에 이 작업 공간의 워커 보고가 있으면 0
has_worker_report() {   # has_worker_report <이전 줄 수>
  tail -n +"$(( $1 + 1 ))" "$INBOX_LOG" 2>/dev/null |
    awk -F'\t' -v ws="$WS" '$2==ws && $3!="watchdog" && $3!="report.sh" {f=1} END {exit f?0:1}'
}
alive_workers() {   # 살아 있는 워커(오케스트레이터 제외)의 별칭, 공백 구분
  local out="" al tab
  while IFS='|' read -r al tab _; do
    [ "$al" = "$ORCH_ALIAS" ] && continue; [ "$tab" = "$ORCH_TAB" ] && continue
    [ -n "$(sess_find "$WS" "$tab" | head -1)" ] && out="$out $al"
  done < <(agents_lines)
  printf '%s' "${out# }"
}
notify() {   # notify <본문> — 로그 한 줄 + 오케스트레이터가 쉬는 중일 때만 그 세션에 전달
  local msg="$1" orch
  harness_log_line "$WS" "watchdog" "$msg" >> "$INBOX_LOG" 2>/dev/null
  orch="$(sess_find "$WS" "$ORCH_TAB" | head -1)"
  if [ -z "$orch" ]; then echo "  (오케스트레이터 세션 '$ORCH_TAB' 없음 — 로그에만 남김)"; return 0; fi
  if sess_busy "$WS" "$orch"; then echo "  (오케스트레이터 작업 중 — 로그에만 남김, 턴이 끝날 때 훅이 주입)"; return 0; fi
  if [ "$(sess_composer "$WS" "$orch" 2>/dev/null || echo unknown)" = "filled" ]; then echo "  (오케스트레이터 입력창 사용 중 — 로그에만 남김)"; return 0; fi
  sess_deliver "$WS" "$orch" "[watchdog] $msg" "orchestrator" || echo "  (전달 미확인 — 다시 보내지 않는다. 본문은 로그에 있다)" >&2
}

seen="$(lines_of)"
# 기준 시각: 마지막 로그 기록과 감시 시작 중 늦은 쪽(분배는 로그에 안 남으므로, 오래된 로그로 바로 알리지 않는다)
last_act="$(now)"
if [ -f "$INBOX_LOG" ]; then m="$(stat -f %m "$INBOX_LOG" 2>/dev/null || stat -c %Y "$INBOX_LOG" 2>/dev/null || echo 0)"; [ "$m" -gt "$last_act" ] && last_act="$m"; fi
pings=0; streak=0; last_ping=0
echo "감시 시작: 작업 공간 $WS, 보고 없음 기준 ${IDLE}초, 확인 간격 ${CHECK}초, 알림 상한 ${MAX}회 ($(sess_adapter_note))"
while :; do
  [ "$ONCE" = 1 ] || sleep "$CHECK"
  cur="$(lines_of)"
  if [ "$cur" -lt "$seen" ]; then seen=0; fi                       # 로그 회전
  if [ "$cur" -gt "$seen" ]; then
    if has_worker_report "$seen"; then last_act="$(now)"; streak=0; fi
    seen="$cur"
  fi
  t="$(now)"; idle=$(( t - last_act ))
  mult=1; i=0; while [ "$i" -lt "$streak" ] && [ "$mult" -lt 8 ]; do mult=$(( mult * 2 )); i=$(( i + 1 )); done   # seq 1 0 은 BSD 에서 거꾸로 센다 — 쓰지 않는다
  gap=$(( IDLE * mult ))
  if [ "$idle" -ge "$IDLE" ] && { [ "$last_ping" = 0 ] || [ $(( t - last_ping )) -ge "$gap" ]; }; then
    alive="$(alive_workers)"
    if [ -n "$alive" ]; then
      pings=$(( pings + 1 )); streak=$(( streak + 1 )); last_ping="$t"
      if [ "$idle" -ge 120 ]; then span="$(( idle / 60 ))분"; else span="${idle}초"; fi
      notify "${span}간 보고 없음, 살아 있는 워커: $alive (감시 알림 $pings/$MAX — 확인·재지시는 오케스트레이터가 한다)"
      seen="$(lines_of)"
      echo "$(date '+%H:%M:%S') 알림 $pings/$MAX (보고 없음 ${idle}초, 다음 알림까지 최소 $(( IDLE * (mult < 8 ? mult * 2 : 8) ))초)"
      [ "$pings" -ge "$MAX" ] && { echo "알림 상한 ${MAX}회 — 감시를 끝낸다."; exit 0; }
    fi
  fi
  [ "$ONCE" = 1 ] && exit 0
done
