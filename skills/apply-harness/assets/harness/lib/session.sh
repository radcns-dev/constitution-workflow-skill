#!/usr/bin/env bash
# session.sh — 하네스 공용 로더. dispatch.sh·report.sh·restore.sh 와 훅이 source 한다.
# 설정(harness.config)을 읽고 세션 어댑터(cmux | files)를 고른다. 터미널 도구에 기대는 부분은 전부 어댑터에 있다.
# 어댑터가 내야 하는 함수(sess_ 접두어): workspace, my_tab, find, deliver, busy, composer, spawn, tabs, screen.

# shellcheck disable=SC2034  # 이 파일의 변수는 source 하는 스크립트들이 쓴다
HARNESS_DIR="${HARNESS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PROJECT_DIR="${PROJECT_DIR:-$(cd "$HARNESS_DIR/.." && pwd)}"
export HARNESS_DIR PROJECT_DIR

# 기본값(설정 파일에 없을 때). 값의 뜻은 harness.config.example 의 주석.
ORCH_TAB="orchestrator-agent"; ORCH_ALIAS="orchestrator"
BACKEND=""
LONG_MSG_LIMIT=2000; REPORT_LIMIT=2400
LOCK_WAIT_SEC=900; INBOX_WAIT_SEC=120; SUBMIT_RETRIES=6
LOG_ROTATE_MB=20
CLAUDE_BIN="claude"; CLAUDE_EXTRA_ARGS=""; ENV_FILE=".env"
DENY_PATHS=""; DENY_BASH="0"; USER_ONLY_AREAS=""; DEPLOY_EXCEPTION=""
WATCHDOG_IDLE_SEC="${WATCHDOG_IDLE_SEC:-900}"; WATCHDOG_CHECK_SEC="${WATCHDOG_CHECK_SEC:-120}"; WATCHDOG_MAX_PINGS="${WATCHDOG_MAX_PINGS:-40}"   # 환경변수로 줘도 되고 harness.config 가 있으면 그 값이 이긴다
TEST_MARK_PREFIX=""; TEST_MARK_EMAIL_DOMAIN=""; REVIEW_POLICY_FILE=""
CHECK_PATHS="tools"; CHECK_BASELINE=""
DOC_STATE="docs/task/active-task.md"; DOC_LOG="docs/log.md"; DOC_LESSONS="docs/_lessons"
# shellcheck source=/dev/null
[ -f "$HARNESS_DIR/harness.config" ] && . "$HARNESS_DIR/harness.config"

INBOX_DIR="$HARNESS_DIR/reports"
INBOX_LOG="$INBOX_DIR/inbox.log"
TASKS_DIR="$HARNESS_DIR/tasks"

# ── 백엔드 선택: harness.config 의 BACKEND 가 우선(cmux|tmux|herdr|files), auto 면 지금 안에서 돌고 있는 도구를 감지한다. ──
# 감지 순서: herdr 패널 안(HERDR_ENV=1) → cmux(CMUX_WORKSPACE_ID) → tmux(TMUX, 또는 세션 HARNESS_TMUX_SESSION 이 이미 있음).
# 지정했는데 쓸 수 없거나 감지에 실패하면 규칙·로그만 쓰는 files 모드로 남고 이유를 BACKEND_REASON 에 적는다(조용히 바꾸지 않는다).
BACKEND_REASON=""
detect_backend() {
  if [ "${HERDR_ENV:-}" = 1 ] && command -v herdr >/dev/null 2>&1; then echo herdr
  elif [ -n "${CMUX_WORKSPACE_ID:-}" ] && command -v cmux >/dev/null 2>&1; then echo cmux
  elif command -v tmux >/dev/null 2>&1 && { [ -n "${TMUX:-}" ] || tmux has-session -t "${HARNESS_TMUX_SESSION:-harness}" 2>/dev/null; }; then echo tmux
  else echo files; fi
}
[ -z "${BACKEND:-}" ] && BACKEND="${SESSION_ADAPTER:-auto}"   # 예전 설정 이름 호환
if [ "$BACKEND" = "auto" ]; then
  BACKEND="$(detect_backend)"
  [ "$BACKEND" = files ] && BACKEND_REASON="(자동 감지 실패: herdr·cmux·tmux 안에서 실행 중이 아님)"
fi
# shellcheck source=/dev/null
. "$HARNESS_DIR/lib/session-common.sh"
# shellcheck source=/dev/null
[ -f "$HARNESS_DIR/lib/session-$BACKEND.sh" ] && . "$HARNESS_DIR/lib/session-$BACKEND.sh" || { BACKEND_REASON="(알 수 없는 BACKEND=$BACKEND)"; BACKEND=files; . "$HARNESS_DIR/lib/session-files.sh"; }
if ! be_available 2>/dev/null; then
  BACKEND_REASON="(BACKEND=$BACKEND 를 지금 쓸 수 없음: 실행 파일이 없거나 그 도구 안이 아님)"; BACKEND=files
  . "$HARNESS_DIR/lib/session-files.sh"
fi

# Windows(Git Bash·MSYS)나 일부 환경은 python3 대신 python 만 있다.
command -v python3 >/dev/null 2>&1 || { command -v python >/dev/null 2>&1 && python3() { python "$@"; }; }

# agents.config: alias|세션이름|에이전트정의|모델|추론강도|모드(claude|tab-only)|추가인자  ('#' 주석, '|' 구분)
agents_lines() { grep -vE '^\s*(#|$)' "$HARNESS_DIR/agents.config" 2>/dev/null || true; }
agent_field() {   # agent_field <alias> <열번호 1~7>
  agents_lines | awk -F'|' -v a="$1" -v n="$2" '$1==a {print $n; exit}'
}
agent_tab() { agent_field "$1" 2; }
# 이름 → 세션 이름. 별칭이 없으면 빈 값.
resolve_tab() {
  local t; t="$(agent_tab "$1")"
  if [ -z "$t" ] && { [ "$1" = "orch" ] || [ "$1" = "$ORCH_ALIAS" ]; }; then t="$ORCH_TAB"; fi
  printf '%s' "$t"
}
# 로그 한 줄: 시각 \t 작업공간 \t 발신 \t 본문(개행·탭은 공백으로 평탄화)
harness_log_line() { printf '%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$(printf '%s' "$3" | tr '\n\r\t' '   ')"; }
file_size() { stat -f %z "$1" 2>/dev/null || stat -c %s "$1" 2>/dev/null || echo 0; }
