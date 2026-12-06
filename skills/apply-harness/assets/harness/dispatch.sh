#!/usr/bin/env bash
# dispatch.sh — 오케스트레이터가 워커에게 작업을 분배한다(규칙 1~7). 분배는 이 스크립트로만, 오케스트레이터만.
#
#   dispatch.sh <별칭> "작업"                  한 워커
#   dispatch.sh <별칭,별칭> "작업"             같은 작업을 여러 워커에
#   dispatch.sh <별칭> "작업A" <별칭> "작업B"  서로 다른 작업을 병렬로
#   dispatch.sh status | check <별칭|all> | whoami | policy | list
#   dispatch.sh start|stop|health <서비스|all>      services.config 의 서비스
#
# 지키는 것: 작업 공간 격리(--workspace 가 현재와 다르면 거부, 종료 7) · 발신 세션이 오케스트레이터가 아니면 거부(종료 1) ·
#   대상 세션 생존 확인 · 보고 규칙 푸터 자동 부착 · 긴 지시는 파일로(분할 전송 안 함).
set -eo pipefail
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session.sh"

WORKSPACE=""; EXPLICIT=""; ARGS=()
for a in "$@"; do
  if [[ "$a" == --workspace=* ]]; then WORKSPACE="${a#--workspace=}"; EXPLICIT="$WORKSPACE"; else ARGS+=("$a"); fi
done
set -- "${ARGS[@]+"${ARGS[@]}"}"
CUR_WS="$(sess_workspace)"
if [ -n "$EXPLICIT" ] && [ -n "$CUR_WS" ] && [ "$EXPLICIT" != "$CUR_WS" ]; then
  echo "✗ 작업 공간 격리 위반: 현재=$CUR_WS, 요청=$EXPLICIT — 다른 프로젝트로 분배하지 않는다." >&2; exit 7
fi
[ -z "$WORKSPACE" ] && WORKSPACE="$CUR_WS"

# 발신자 가드(규칙 2): 워커가 다른 워커에게 지시하지 못한다. 세션을 식별할 수 없으면(사용자가 직접 실행) 통과.
guard() {
  [ "${DISPATCH_SKIP_GUARD:-0}" = "1" ] && return 0
  local me; me="$(sess_my_tab)"
  if [ -n "$me" ] && [ "$me" != "$ORCH_TAB" ]; then
    echo "✗ 분배 거부: 이 세션('$me')은 오케스트레이터가 아니다. 수정 요청·후속 작업은 .harness/report.sh 로 보고한다." >&2; exit 1
  fi
}

footer() {
  printf '\n\n──────────\n[보고 규칙 — 절대 준수] 이 작업 턴의 마지막 행동은 반드시 Bash 도구로 `.harness/report.sh --stdin <<'"'"'EOF'"'"'` 형식(본문 = 실제 결과, 예시 문자열을 그대로 보내지 말 것)을 실행해 오케스트레이터에 보고하는 것이다(완료·실패·차단·진단 결과 전부). 말머리는 `[역할 완료|실패|차단]`. 입력창에 보고 문장을 타이핑하지 말고, 명령을 본문에 적어 두는 것은 보고가 아니다. 다른 에이전트에게 직접 지시하지 말 것. 커밋·푸시·배포는 사용자 명령 없이 하지 않는다. 프로젝트 정책: `.harness/dispatch.sh policy`.'
}

send_one() {   # send_one <별칭> <작업>
  local alias="$1" task="$2" tab sf n
  tab="$(resolve_tab "$alias")"
  if [ -z "$tab" ]; then echo "✗ 알 수 없는 별칭: $alias  (목록: dispatch.sh list)" >&2; return 1; fi
  sf="$(sess_find "$WORKSPACE" "$tab" | head -1)"
  n="$(sess_find "$WORKSPACE" "$tab" | grep -c . || true)"
  if [ -z "$sf" ]; then echo "✗ [$WORKSPACE] 세션 '$tab' 이 없다. restore.sh 로 띄우거나 dispatch.sh status 로 확인." >&2; return 1; fi
  if [ "$n" -gt 1 ]; then echo "✗ 세션 '$tab' 이 ${n}개 — 모호해서 보내지 않는다." >&2; return 1; fi
  local f
  f="$(footer)"
  if [ $(( ${#task} + ${#f} )) -gt "$LONG_MSG_LIMIT" ]; then
    # 긴 지시: 파일에 쓰고 포인터 한 통만 보낸다(분할 전송 금지 — 뒷조각이 입력창에 갇힌다).
    mkdir -p "$TASKS_DIR"
    local olen=${#task}
    local sp stamp
    stamp="$(date +%Y%m%d-%H%M%S)"
    sp="$TASKS_DIR/${alias}-${stamp}-$$.md"
    printf '%s\n' "$task" > "$sp"
    task="[긴 지시 — 파일로 전달] 이번 작업 지시 전문은 아래 파일에 있다. 먼저 Read 로 읽고 그대로 수행하라. 이 한 통이 전부다(분할 전송 아님).
지시 파일: $sp
요지: $(printf '%s' "$task" | head -c 200 | tr '\n' ' ')…"
    echo "  📄 ${olen}자 → 지시 파일 $sp"
  fi
  echo "🚀 [$WORKSPACE] $alias → $tab"
  if sess_deliver "$WORKSPACE" "$sf" "${task}${f}" "$alias"; then echo "✓ 전송+제출 확인"; else
    echo "✗ 전송 미확인 — 수신 화면을 먼저 확인하고 같은 지시를 맹목 재전송하지 말 것." >&2; return 1; fi
}

svc_lines() { grep -vE '^\s*(#|$)' "$HARNESS_DIR/services.config" 2>/dev/null || true; }
svc_field() { svc_lines | awk -F'|' -v a="$1" -v n="$2" '$1==a {print $n; exit}'; }
svc_names() { svc_lines | awk -F'|' '{print $1}'; }
svc_pid_file() { echo "$HARNESS_DIR/logs/$1.pid"; }
port_listening() { { exec 3<>"/dev/tcp/127.0.0.1/$1"; } 2>/dev/null && { exec 3>&-; return 0; } || return 1; }

svc_start() {
  local n="$1" path port cmd; path="$(svc_field "$n" 3)"; port="$(svc_field "$n" 4)"; cmd="$(svc_field "$n" 5)"
  [ -z "$path" ] && { echo "✗ 서비스 없음: $n" >&2; return 1; }
  [ -z "$cmd" ] && { echo "✗ $n: 시작 명령(5열)이 비었다" >&2; return 1; }
  if [ -n "$port" ] && port_listening "$port"; then echo "– $n (:$port) 이미 기동 중 — 건너뜀(재기동은 stop 뒤 start)"; return 0; fi
  mkdir -p "$HARNESS_DIR/logs"
  # shellcheck source=/dev/null
  ( cd "$PROJECT_DIR/$path" && { [ -f "$PROJECT_DIR/$ENV_FILE" ] && set -a && . "$PROJECT_DIR/$ENV_FILE" && set +a; true; } \
    && nohup bash -c "$cmd" > "$HARNESS_DIR/logs/$n.log" 2>&1 & echo $! > "$(svc_pid_file "$n")" )
  echo "✓ $n 기동 요청 (log=.harness/logs/$n.log) — 뜬 뒤 'health $n' 으로 새 코드가 도는지 확인한다(규칙 33)"
}
svc_stop() {
  local n="$1" pf pid; pf="$(svc_pid_file "$n")"
  if [ -f "$pf" ]; then pid="$(cat "$pf")"; kill "$pid" 2>/dev/null && echo "✓ $n 정지(pid $pid)" || echo "– $n 이미 없음"; rm -f "$pf"; else echo "– $n pid 기록 없음"; fi
}
svc_health() {
  local n="$1" port url pid st; port="$(svc_field "$n" 4)"; url="$(svc_field "$n" 6)"
  pid="$(cat "$(svc_pid_file "$n")" 2>/dev/null || true)"
  st="없음"; [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && st="$(ps -o lstart= -p "$pid" 2>/dev/null | sed 's/^ *//')"
  local up="DOWN"; [ -n "$port" ] && port_listening "$port" && up="LISTEN"
  local h="-"; [ -n "$url" ] && h="$(curl -s -o /dev/null -m 3 -w '%{http_code}' "$url" 2>/dev/null || echo ---)"
  printf '%-24s :%-6s %-6s 시작=%s  health(%s)=%s\n' "$n" "${port:--}" "$up" "$st" "${url:--}" "$h"
}
each_svc() {   # each_svc <함수> <이름|all>
  local fn="$1" t="$2" n
  if [ "$t" = all ]; then for n in $(svc_names); do "$fn" "$n"; done; else "$fn" "$t"; fi
}

cmd="${1:-}"
case "$cmd" in
  ""|-h|--help) sed -n '2,13p' "$0"; exit 1 ;;
  whoami) echo "작업 공간: $WORKSPACE  프로젝트: $PROJECT_DIR  하네스: $HARNESS_DIR"; echo "내 세션: $(sess_my_tab)  오케스트레이터: $ORCH_TAB"; sess_adapter_note ;;
  list) agents_lines | awk -F'|' '{printf "%-12s → %-28s 정의=%s 모델=%s 강도=%s 모드=%s\n",$1,$2,$3,$4,$5,$6}' ;;
  policy)
    echo "사용자 전담 영역: ${USER_ONLY_AREAS:-(미설정)}"; echo "배포 예외: ${DEPLOY_EXCEPTION:-(없음 — 배포는 전부 사용자 몫)}"
    echo "시험 자료 표식: ${TEST_MARK_PREFIX:-(미설정)} / ${TEST_MARK_EMAIL_DOMAIN:-(미설정)}"; echo "리뷰 정책 파일(재지적 금지 목록): ${REVIEW_POLICY_FILE:-(미설정)}"
    echo "문서 위치: 현재 상태=$DOC_STATE  이력=$DOC_LOG  교훈=$DOC_LESSONS"; echo "검사: 대상=$CHECK_PATHS 기준선=${CHECK_BASELINE:-(없음)}" ;;
  status)
    echo "작업 공간 $WORKSPACE — $(sess_adapter_note)"
    printf '%-12s %-28s %s\n' 별칭 세션 상태
    while IFS='|' read -r al tab _; do
      sf="$(sess_find "$WORKSPACE" "$tab" | head -1)"
      if [ -z "$sf" ]; then s="없음"; elif sess_busy "$WORKSPACE" "$sf"; then s="작업 중"; else s="대기"; fi
      printf '%-12s %-28s %s\n' "$al" "$tab" "$s"
    done < <(agents_lines)
    echo; echo "서비스:"; for n in $(svc_names); do svc_health "$n"; done ;;
  check)
    t="${2:-all}"; rc=0
    while IFS='|' read -r al tab _; do
      [ "$t" != all ] && [ "$t" != "$al" ] && continue
      if [ -n "$(sess_find "$WORKSPACE" "$tab" | head -1)" ]; then echo "✓ $al ($tab) 생존"; else echo "✗ $al ($tab) 없음"; rc=1; fi
    done < <(agents_lines); exit $rc ;;
  start) each_svc svc_start "${2:?서비스 이름 또는 all}" ;;
  stop) each_svc svc_stop "${2:?서비스 이름 또는 all}" ;;
  health) each_svc svc_health "${2:-all}" ;;
  *)
    guard
    rc=0
    while [ $# -ge 2 ]; do
      targets="$1"; task="$2"; shift 2
      IFS=',' read -ra AL <<< "$targets"
      for al in "${AL[@]}"; do send_one "$al" "$task" || rc=1; done
    done
    [ $# -eq 1 ] && { echo "✗ 작업 문구가 빠졌다: '$1' 뒤에 작업을 적는다." >&2; rc=1; }
    exit $rc ;;
esac
