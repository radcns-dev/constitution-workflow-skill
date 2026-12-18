#!/usr/bin/env bash
# wait-report.sh — 보고 로그(inbox.log)에 새 줄이 생길 때까지 기다린다. 오케스트레이터가 보고를 기다리며 쉴 때 쓴다.
#
#   bash .harness/wait-report.sh [기준 줄 수] [--timeout <초>]
#     기준 줄 수   이 줄 수를 넘는 새 줄이 생기면 그 줄들을 출력하고 끝낸다(생략하면 지금 줄 수)
#     --timeout    기본 3600초(60분). 넘으면 종료 코드 1
#   지금 줄 수 알기: wc -l < .harness/reports/inbox.log
#
# 에이전트 도구의 포그라운드 명령은 시간 제한(예: 10분)이 있으니 백그라운드 실행으로 띄우고 끝나면 결과를 읽는다.
# 로그가 회전돼 줄 수가 줄면 새 파일의 줄을 모두 새 줄로 본다. 터미널 도구를 쓰지 않는다(파일만 본다).
# 종료 코드: 0 새 줄 있음 · 1 시간 초과 · 2 인자 오류
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$HARNESS_DIR/reports/inbox.log"
BASE=""; TIMEOUT=3600; POLL="${WAIT_REPORT_POLL_SEC:-2}"
while [ $# -gt 0 ]; do case "$1" in
  --timeout) TIMEOUT="${2:-}"; shift 2 ;;
  -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
  *) BASE="$1"; shift ;; esac; done
count() { [ -f "$LOG" ] && wc -l < "$LOG" | tr -d ' ' || echo 0; }
[ -z "$BASE" ] && BASE="$(count)"
case "$BASE$TIMEOUT" in *[!0-9]*) echo "✗ 기준 줄 수와 --timeout 은 숫자다" >&2; exit 2 ;; esac
end=$(( $(date +%s) + TIMEOUT ))
while :; do
  n="$(count)"
  if [ "$n" -lt "$BASE" ]; then BASE=0; fi
  if [ "$n" -gt "$BASE" ]; then
    echo "새 보고 $(( n - BASE ))줄(기준 $BASE → $n):"; tail -n +"$(( BASE + 1 ))" "$LOG" | head -n $(( n - BASE )); exit 0
  fi
  [ "$(date +%s)" -ge "$end" ] && { echo "시간 초과(${TIMEOUT}초) — 새 보고 없음(기준 $BASE줄)"; exit 1; }
  sleep "$POLL"
done
