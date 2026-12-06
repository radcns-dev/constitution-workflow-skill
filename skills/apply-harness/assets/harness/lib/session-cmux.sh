#!/usr/bin/env bash
# session-cmux.sh — 백엔드: cmux. cmux 명령은 이 파일에만 있다. 세션 = cmux 탭, 작업 공간 = cmux 워크스페이스.
# 식별자는 UUID 만 쓴다: 숫자 ref(surface:N)는 명령마다 번호 체계가 달라 엉뚱한 탭을 건드린다.
be_available() { command -v cmux >/dev/null 2>&1 && [ -n "${CMUX_WORKSPACE_ID:-}" ]; }
be_workspace() { printf '%s' "${CMUX_WORKSPACE_ID:-$(cmux list-workspaces 2>/dev/null | grep '\[selected\]' | grep -oE 'workspace:[0-9]+' | head -1)}"; }
_tree_both() { cmux tree --workspace "$1" --id-format both 2>/dev/null || true; }
be_my_tab() {
  [ -z "${CMUX_WORKSPACE_ID:-}" ] || [ -z "${CMUX_SURFACE_ID:-}" ] && return 0
  _tree_both "$CMUX_WORKSPACE_ID" | grep -F "$CMUX_SURFACE_ID" | sed -E 's/.*"([^"]+)".*/\1/' | head -1 | sed -E 's/^[^A-Za-z0-9]+//' || true
}
be_find() {   # 탭 이름 앞의 스피너 글리프를 떼고 정확히 비교
  _tree_both "$1" | awk -v t="$2" '
    match($0, /"[^"]*"/) {
      name = substr($0, RSTART+1, RLENGTH-2); gsub(/^[^A-Za-z0-9]+/, "", name)
      if (name == t) for (i=1;i<=NF;i++) if ($i ~ /^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$/) { print $i; break }
    }'
}
be_tabs() { _tree_both "$1" | sed -nE 's/.*"([^"]+)".*/\1/p' | sed -E 's/^[^A-Za-z0-9]+//'; }
be_send_text() { cmux send --workspace "$1" --surface "$2" -- "$3"; }
be_send_key() { case "$3" in enter) cmux send-key --workspace "$1" --surface "$2" enter ;; esc) cmux send-key --workspace "$1" --surface "$2" escape ;; ctrl+c) cmux send-key --workspace "$1" --surface "$2" ctrl+c ;; esac; }
be_screen() { cmux capture-pane --workspace "$1" --surface "$2" --lines "$3" 2>/dev/null || true; }
be_spawn() {
  local ws="$1" tab="$2" cwd="$3" cmd="$4" out sf
  out="$(cmux new-surface --workspace "$ws" --type terminal 2>&1)" || { echo "  ✗ 탭 생성 실패: $out" >&2; return 1; }
  sf="$(printf '%s' "$out" | grep -oE 'surface:[0-9]+' | head -1)"
  [ -z "$sf" ] && { echo "  ✗ 새 탭을 식별하지 못함: $out" >&2; return 1; }
  cmux rename-tab --workspace "$ws" --surface "$sf" "$tab" >/dev/null 2>&1 || true
  if [ -n "$cmd" ]; then
    cmux send --workspace "$ws" --surface "$sf" -- "cd $cwd && $cmd" >/dev/null 2>&1 || true
    sleep 2; cmux send-key --workspace "$ws" --surface "$sf" enter >/dev/null 2>&1 || true
  fi
}
be_close() { cmux close-surface --workspace "$1" --surface "$2" >/dev/null 2>&1 || true; }
be_note() { echo "cmux 백엔드 — 작업 공간 $(be_workspace)"; }
