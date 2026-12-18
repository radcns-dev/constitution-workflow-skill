#!/usr/bin/env bash
# session-tmux.sh — 백엔드: tmux. 세션 = tmux 창(window)의 활성 패널, 작업 공간 = tmux 세션 이름.
# 식별자는 패널 ID(%N). 창 이름은 new-window -n 으로 붙이면 automatic-rename 이 꺼진다(오케스트레이터 창은 직접 rename-window 한다).
# 안에서 실행 중이 아니면(TMUX 없음) HARNESS_TMUX_SESSION(기본 harness)을 작업 공간으로 본다 — 세션이 있을 때만 사용 가능.
TMUX_WS="${HARNESS_TMUX_SESSION:-harness}"
be_available() {
  command -v tmux >/dev/null 2>&1 || return 1
  [ -n "${TMUX:-}" ] && return 0
  tmux has-session -t "$TMUX_WS" 2>/dev/null
}
be_workspace() {
  if [ -n "${TMUX_PANE:-}" ]; then tmux display-message -p -t "$TMUX_PANE" '#S' 2>/dev/null
  elif [ -n "${TMUX:-}" ]; then tmux display-message -p '#S' 2>/dev/null
  else printf '%s' "$TMUX_WS"; fi
}
be_my_tab() { [ -n "${TMUX_PANE:-}" ] && tmux display-message -p -t "$TMUX_PANE" '#W' 2>/dev/null || true; }
# 구분자로 탭을 쓰지 않는다: tmux 3.6 은 -F 출력의 제어 문자(탭 포함)를 '_' 로 바꾼다. 패널 ID(%N)를 앞에 두고 첫 공백에서 자른다.
be_find() { tmux list-windows -t "$1" -F '#{pane_id} #{window_name}' 2>/dev/null | awk -v t="$2" '{ id=$1; name=substr($0, length($1)+2); if (name==t) print id }'; }
be_tabs() { tmux list-windows -t "$1" -F '#{window_name}' 2>/dev/null; }
be_send_text() { tmux send-keys -t "$2" -l -- "$3"; }       # -l: 키 이름이 아니라 글자 그대로
be_send_key() { case "$3" in enter) tmux send-keys -t "$2" Enter ;; esc) tmux send-keys -t "$2" Escape ;; ctrl+c) tmux send-keys -t "$2" C-c ;; esac; }
be_screen() { tmux capture-pane -p -t "$2" 2>/dev/null; }   # 뷰포트 전체. 빈 줄 정리와 줄 수 자르기는 sess_screen 이 한다
be_spawn() {
  local ws="$1" name="$2" cwd="$3" cmd="$4" id
  tmux has-session -t "$ws" 2>/dev/null || { tmux new-session -d -s "$ws" -n "$name" -c "$cwd" || return 1; id="$(tmux list-windows -t "$ws" -F '#{pane_id}' | head -1)"; }
  [ -z "${id:-}" ] && { id="$(tmux new-window -d -P -F '#{pane_id}' -t "$ws:" -n "$name" -c "$cwd")" || { echo "  ✗ 창 생성 실패" >&2; return 1; }; }
  if [ -n "$cmd" ]; then tmux send-keys -t "$id" -l -- "$cmd"; tmux send-keys -t "$id" Enter; fi
}
be_close() { tmux kill-pane -t "$2" 2>/dev/null || true; }
be_note() { echo "tmux 백엔드 — 작업 공간(세션) $(be_workspace)"; }
