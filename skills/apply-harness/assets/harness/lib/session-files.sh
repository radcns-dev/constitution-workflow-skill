#!/usr/bin/env bash
# session-files.sh — 백엔드: 파일 모드. 터미널 도구가 없거나 감지되지 않을 때(또는 시험·모의) 규칙·로그만 쓰는 모드.
# 세션 = $HARNESS_DIR/.sessions/<이름>.session, 전달 = <이름>.inbox 에 덧붙이기. 워커가 그 파일을 읽는다(사람이든 감시 스크립트든).
# 현재 세션 이름은 환경변수 HARNESS_TAB 로 알린다. 세션을 띄우지는 않는다(be_spawn 은 파일만 만들고 명령을 안내한다).
SESS_DIR="$HARNESS_DIR/.sessions"
be_available() { return 0; }
be_workspace() { echo "local"; }
be_my_tab() { printf '%s' "${HARNESS_TAB:-}"; }
be_find() { [ -f "$SESS_DIR/$2.session" ] && printf '%s\n' "$2" || true; }
be_tabs() { ls "$SESS_DIR" 2>/dev/null | sed -n 's/\.session$//p'; }
be_send_text() { :; }
be_send_key() { :; }
be_screen() { tail -n "$3" "$SESS_DIR/$2.inbox" 2>/dev/null || true; }
be_spawn() { mkdir -p "$SESS_DIR"; : > "$SESS_DIR/$2.session"; [ -n "$4" ] && echo "  (files 백엔드: 세션을 띄우지 않는다. 그 세션에서 직접 실행: $4)"; true; }
be_close() { rm -f "$SESS_DIR/$2.session"; }
be_note() { echo "files 백엔드 — 터미널 도구 없이 규칙·로그 모드로 동작한다(세션은 .harness/.sessions/ 의 파일). ${BACKEND_REASON:-}"; }
# 전달은 파일에 덧붙이는 것이 전부다(제출 확인 개념 없음).
sess_deliver() { mkdir -p "$SESS_DIR"; printf '\n=== %s ===\n%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$3" >> "$SESS_DIR/$2.inbox"; }
sess_busy() { [ -f "$SESS_DIR/$2.busy" ]; }
sess_composer() { echo empty; }
