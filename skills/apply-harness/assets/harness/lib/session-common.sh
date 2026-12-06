#!/usr/bin/env bash
# session-common.sh — 세션 어댑터 공통부. 백엔드(cmux|tmux|herdr)가 아래 be_ 원시 함수만 내면, 입력창 판정·작업 중 판정·
# 전달 확인(sess_deliver)은 여기서 한 번만 구현한다. dispatch·report·restore·훅은 sess_ 함수만 부르고 터미널 도구 명령을 직접 부르지 않는다.
#
# 백엔드가 내야 하는 함수(be_ 원시 함수):
#   be_available                    이 도구를 지금 쓸 수 있으면 0 (실행 파일 + 실행 중인 서버/세션 안)
#   be_workspace                    작업 공간 식별자(격리 기준). 못 구하면 빈 값
#   be_my_tab                       지금 이 세션(탭·창·패널)의 이름. 못 구하면 빈 값
#   be_find <ws> <이름>             이름이 정확히 같은 세션의 식별자를 줄마다 하나(여럿이면 여러 줄)
#   be_tabs <ws>                    세션 이름 목록
#   be_send_text <ws> <id> <텍스트>  입력창에 텍스트만 붙인다(Enter 안 보냄, 줄바꿈 없음)
#   be_send_key <ws> <id> <키>      enter | esc | ctrl+c 중 하나
#   be_screen <ws> <id> <줄수>      화면 끝부분 텍스트
#   be_spawn <ws> <이름> <cwd> <명령> 새 세션을 만들고 이름을 붙이고 명령을 실행(명령이 비면 만들기만)
#   be_close <ws> <id>              세션 닫기
#   be_note                         한 줄 설명
# 선택(공통 구현을 덮어쓰려면): sess_deliver

sess_workspace() { be_workspace; }
sess_my_tab() { be_my_tab; }
sess_find() { be_find "$@"; }
sess_tabs() { be_tabs "$@"; }
# 화면 끝부분: 뒤쪽 빈 줄(뷰포트 아래 빈칸)을 떼고 마지막 N 줄. 입력줄 판정은 "내용이 있는 마지막 줄들"만 봐야 한다.
sess_screen() {
  be_screen "$1" "$2" "${3:-16}" | awk '{ l[NR]=$0 } END { n=NR; while (n>0 && l[n] ~ /^[[:space:]]*$/) n--; s=n-'"${3:-16}"'+1; if (s<1) s=1; for (i=s;i<=n;i++) print l[i] }'
}
sess_spawn() { be_spawn "$@"; }
sess_close() { be_close "$@"; }
sess_adapter_note() { be_note; }

# 입력창 상태: filled | empty | unknown. 화면 맨 아래의 마지막 입력줄만 본다(제출된 말풍선도 같은 기호로 그려진다).
# ❯ ›(U+276F U+203A)·줄머리 >·┃ 박스(상태줄 'Build auto ·' 로 끝나는 CLI)를 안다.
sess_composer() {
  sess_screen "$1" "$2" 16 | perl -CSD -e '
    my $state="unknown"; my $box="";
    while (my $l=<STDIN>) {
      if ($l =~ /^\s*\x{2503}(.*)$/) {
        my $c=$1;
        if ($c =~ /Build auto\s*\x{00b7}/) { my $t=$box; $t =~ s/[\s\x{a0}]+//g; $t =~ s/[\x{2500}-\x{257f}]+//g; $state=length($t)?"filled":"empty"; $box=""; }
        elsif ($c =~ /^\s{6,}\S/) { }
        else { $box .= $c; }
        next;
      }
      $box="";
      if ($l =~ /[\x{276f}\x{203a}](.*)$/ || $l =~ /^\s*>(.*)$/) {
        my $r=$1;
        if ($r =~ /Press up to edit queued messages/) { $state="empty"; next; }
        $r =~ s/[\s\x{a0}]+//g; $r =~ s/[\x{2500}-\x{257f}]+//g;
        $state=length($r)?"filled":"empty";
      }
    }
    print $state;' 2>/dev/null || printf 'unknown'
}

# 작업 중 여부(보조 신호). 큐에 쌓였다는 표시도 작업 중으로 본다.
_busy_screen() {
  sess_screen "$1" "$2" 16 | grep -qE 'esc to interrupt|esc interrupt|Esc to cancel|Press up to edit queued messages|still thinking|\(([0-9]+m )?[0-9]+s · |· [0-9]+(\.[0-9]+)?[ms]+[[:space:]]*$|▣[[:space:]]+Build[[:space:]]*·'
}
sess_busy() { _busy_screen "$@"; }
_has_queued() { sess_screen "$1" "$2" 16 | grep -qE 'Press up to edit queued messages|[0-9]+ queued message'; }
# 줄바꿈은 제출(Enter)로 읽히므로 " | " 로 평탄화한다.
_flatten() { printf '%s' "$1" | perl -0777 -pe 's/\\/\\\\/g; s/\r\n/ | /g; s/\n/ | /g; s/\r/ | /g'; }

# sess_deliver <ws> <id> <text> <label> → 0 = 제출 확인, 1 = 미확인(입력창 잔존 의심). 재전송은 호출한 쪽도 하지 않는다.
# 성공 = 입력창에 글이 앉은 것(filled)을 실제로 본 뒤 비워짐(empty)으로 바뀐 것(규칙 6). 애매하면 "미확인"이고 "전달됐다고 가정"하지 않는다.
sess_deliver() {
  local ws="$1" sf="$2" raw="$3" label="${4:-target}" esc st="unknown" landed=0 ok=0 n was=0 now=0 try poll
  esc="$(_flatten "$raw")"
  sess_busy "$ws" "$sf" && was=1
  [ ${#raw} -gt 2500 ] && echo "  ⚠️  [submit] ${#raw}자 — 길면 붙여넣기가 통째로 실패한다(권장 2500자 이하). 긴 지시는 파일로 보낸다." >&2
  for try in 1 2 3; do
    be_send_text "$ws" "$sf" "$esc" 2>/dev/null || true
    poll=30; [ "$try" -gt 1 ] && poll=10
    for _ in $(seq 1 "$poll"); do
      [ "$(sess_composer "$ws" "$sf")" = "filled" ] && { landed=1; break; }
      [ "$was" = 0 ] && sess_busy "$ws" "$sf" && break
      sleep 0.5
    done
    [ "$landed" = 1 ] && break
    [ "$was" = 0 ] && sess_busy "$ws" "$sf" && break   # 이미 제출돼 일을 시작했으면 다시 붙이면 중복
    [ "$try" -lt 3 ] && echo "  ↻ [submit] 안착 미확인 — 재붙여넣기 $((try+1))/3" >&2
  done
  for n in $(seq 1 "${SUBMIT_RETRIES:-6}"); do
    be_send_key "$ws" "$sf" enter 2>/dev/null || true
    [ "$n" -eq 1 ] && { sleep 0.4; be_send_key "$ws" "$sf" enter 2>/dev/null || true; }
    sleep 0.6
    st="$(sess_composer "$ws" "$sf")"; [ "$st" = "filled" ] && landed=1
    now=0; sess_busy "$ws" "$sf" && now=1
    [ "$landed" = 1 ] && [ "$st" = "empty" ] && { ok=1; break; }
    [ "$was" = 0 ] && [ "$now" = 1 ] && [ "$st" != "filled" ] && { ok=1; break; }
    [ "$was" = 1 ] && [ "$landed" = 1 ] && [ "$st" != "filled" ] && { ok=1; break; }
    sleep "$n"
  done
  if [ "$ok" != 1 ] && [ "$was" = 0 ]; then   # 늦은 제출을 관망하며 Enter 로 민다(빈 입력창의 Enter 는 무해)
    for _ in $(seq 1 20); do
      be_send_key "$ws" "$sf" enter 2>/dev/null || true; sleep 1
      st="$(sess_composer "$ws" "$sf")"
      sess_busy "$ws" "$sf" && [ "$st" != "filled" ] && { ok=1; break; }
    done
  fi
  if [ "$ok" != 1 ]; then
    st="$(sess_composer "$ws" "$sf")"
    [ "$st" != "filled" ] && _has_queued "$ws" "$sf" && { echo "  ✓ [submit] $label: 큐 적재 확인(작업 중 세션) — 제출 완료." >&2; ok=1; }
  fi
  [ "$ok" = 1 ] && return 0
  echo "" >&2
  echo "‼️  [submit] $label($sf): Enter 재시도 후에도 제출 미확인 (landed=$landed, composer=$st, was_busy=$was)." >&2
  echo "   수신 화면을 먼저 확인할 것(같은 지시를 맹목적으로 다시 보내지 말 것). 화면 읽기는 어댑터의 sess_screen." >&2
  return 1
}
