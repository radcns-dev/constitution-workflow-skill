#!/usr/bin/env bash
# session-herdr.sh — 백엔드: herdr(https://herdr.dev, 저장소 herdrdev/herdr). 세션 = herdr 패널(라벨로 식별), 작업 공간 = herdr 워크스페이스.
# 명령은 공식 저장소 v0.9.5 의 소스·스킬 문서(skills/herdr/SKILL.md, src/cli/*.rs 사용법, src/api/schema)에서 확인한 것만 썼다.
# macOS·herdr 0.9.5 의 별도 세션에서 세션 생성·찾기·입력창 판정·전달·watchdog 알림을 시험했다(0.6.1). 확인한 범위는 README 의 지원 목록 표.
# herdr 는 자기 패널 안에서만 제어한다(HERDR_ENV=1): 바깥에서 포커스된 세션을 건드리지 않는다.
# 응답은 JSON({"result":{...}}), 오류는 stderr JSON + 종료 1. JSON 해석은 python3.
be_available() { command -v herdr >/dev/null 2>&1 && [ "${HERDR_ENV:-}" = 1 ] && [ -n "${HERDR_WORKSPACE_ID:-}" ]; }
be_workspace() { printf '%s' "${HERDR_WORKSPACE_ID:-}"; }
_pj() { python3 -c 'import json,sys
try: d=json.load(sys.stdin)
except Exception: sys.exit(0)
'"$1" 2>/dev/null; }
be_my_tab() { [ -n "${HERDR_PANE_ID:-}" ] && herdr pane get "$HERDR_PANE_ID" 2>/dev/null | _pj 'print((d.get("result",{}).get("pane",{}).get("label") or ""))'; }
be_find() { _T="$2" herdr pane list --workspace "$1" 2>/dev/null | _T="$2" _pj 'import os
t=os.environ.get("_T","")
for p in d.get("result",{}).get("panes",[]):
    if p.get("label")==t: print(p["pane_id"])'; }
be_tabs() { herdr pane list --workspace "$1" 2>/dev/null | _pj 'for p in d.get("result",{}).get("panes",[]):
    if p.get("label"): print(p["label"])'; }
be_send_text() { herdr pane send-text "$2" "$3" >/dev/null; }
be_send_key() { herdr pane send-keys "$2" "$3" >/dev/null; }          # 논리 키 이름: enter, esc, ctrl+c
be_screen() { herdr pane read "$2" --source visible --lines "$3" 2>/dev/null; }   # 기본 출력은 JSON 이 아니라 화면 텍스트(시험으로 확인)
be_spawn() {
  local ws="$1" name="$2" cwd="$3" cmd="$4" out id
  out="$(herdr tab create --workspace "$ws" --cwd "$cwd" --label "$name" --no-focus 2>&1)" || { echo "  ✗ 탭 생성 실패: $out" >&2; return 1; }
  id="$(printf '%s' "$out" | _pj 'print(d.get("result",{}).get("root_pane",{}).get("pane_id",""))')"
  [ -z "$id" ] && { echo "  ✗ 새 패널을 식별하지 못함: $out" >&2; return 1; }
  herdr pane rename "$id" "$name" >/dev/null 2>&1 || true      # be_find 는 패널 라벨로 찾는다
  [ -n "$cmd" ] && herdr pane run "$id" "$cmd" >/dev/null 2>&1     # 텍스트와 Enter 를 한 번에 큐에 넣는다
  true
}
# herdr 는 패널에서 인식한 에이전트의 상태(idle|working|blocked|done|unknown)를 스스로 알려 준다(pane get 의 agent_status).
# 인식된 상태가 있으면 그것을 쓰고(working·blocked = 작업 중), unknown 이면 화면 모양 판정으로 되돌아간다.
sess_busy() {
  local st; st="$(herdr pane get "$2" 2>/dev/null | _pj 'print(d.get("result",{}).get("pane",{}).get("agent_status",""))')"
  case "$st" in working|blocked) return 0 ;; idle|done) return 1 ;; *) _busy_screen "$@" ;; esac
}
be_close() { herdr pane close "$2" >/dev/null 2>&1 || true; }
be_note() { echo "herdr 백엔드 — 워크스페이스 ${HERDR_WORKSPACE_ID:-?}"; }
