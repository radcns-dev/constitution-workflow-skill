# Changelog

## 0.6.2 — 2026-12-21

0.6.1 을 실제 프로젝트에 적용하다 나온 문제 두 가지를 고쳤다. 규칙 번호와 뜻은 그대로다.

- **`--update` 가 프로젝트 규칙을 지우던 문제.** `.harness/RULES.md` 를 플러그인 정본으로 통째로 바꿔서, 프로젝트가 덧붙인 규칙이 사라졌다. 이제 정본 끝에 `## 프로젝트 규칙` 절과 표시 줄(`<!-- harness:project-rules … -->`)이 있고, 갱신할 때 표시 줄 아래는 그대로 옮긴다. 표시 줄이 없는 예전 RULES.md(0.6.1 이하)는 예전 정본(0.5.0·0.6.0~0.6.1)에 없던 줄만 골라 표시 줄 아래로 옮기고 확인 주석을 단다(새 `scripts/merge-rules.py`, `assets/harness/rules-known-lines.txt`). 프로젝트 규칙만 있고 정본이 같으면 "이미 같은 파일"로 보고 백업도 만들지 않는다.
- **`secret-guard.py` 가 너무 많이 막던 문제.** 명령 글자에 `.env` 가 들어 있기만 해도 막아서, 코드 속 문자열이나 grep 패턴에도 걸렸다. 이제 경로 조각이 가리키는 파일·폴더가 실제로 있을 때만 막는다. 기준 폴더는 작업 폴더·프로젝트 루트·명령 안의 `cd` 대상이다. 남는 경우: 그 자리에 실제 `.env` 가 있으면 문자열로 적은 것도 막힌다(스크립트를 파일로 빼면 된다). 없는 비밀 파일을 새로 만드는 명령은 통과한다.
- **알아 둘 것.** settings.json 의 Read deny 규칙(`Read(./.env)` 등)은 프로젝트 기준 경로라 프로젝트 밖의 `.env` 는 읽기 도구로 열린다. Bash 로 읽는 것은 경로와 상관없이 `secret-guard` 가 막는다.

## 0.6.1 — 2026-12-19

0.6.0 을 실제 터미널 도구에서 시험하다 찾은 문제를 고치고, 비밀 파일 차단의 빈틈을 메웠다. 규칙 번호와 뜻은 그대로다.

- **비밀 경로 명령 가드 훅 `secret-guard.py`(새 장치).** PreToolUse(Bash) 훅이다. 명령 이름과 상관없이 명령 안의 경로 조각(따옴표·변수·`~`·글로브를 풀어서)을 `DENY_PATHS` 와 맞춰 보고, 맞으면 실행 전에 막는다. 0.6.0 의 Bash deny 는 `cat`·`head`·`tail`·`less`·`grep` 만 막아서 `sed`·`awk`·`python`·`source`·`cp` 로는 읽혔다. `DENY_BASH="1"` 이고 `DENY_PATHS` 가 비어 있지 않을 때만 동작하므로, `DENY_PATHS` 를 일부러 비워 둔 프로젝트에는 영향이 없다. `.env.example` 은 막지 않는다. 권한 확인을 끈 모드에서 실제 Claude Code 로 시험했다(`sed`·`awk`·`python -c`·`cp` 차단, `.env.example`·`ls` 통과, 값 노출 없음). 한계: 변수 조립·인코딩한 경로·디렉터리 통째 검색은 못 잡는다(실수 방지용).
- **tmux 백엔드가 세션을 못 찾던 문제.** tmux 3.6a 는 `list-windows -F` 출력의 탭을 `_` 로 바꾼다. 그래서 이름과 패널 ID 를 탭으로 나누던 `be_find` 가 아무것도 찾지 못했고, 분배·보고·감시가 모두 세션을 못 찾았다. 패널 ID 를 앞에 두고 첫 공백에서 자르도록 바꿨다(3.8 에서도 같은 결과).
- **watchdog 실제 도구 시험.** tmux 3.6a·herdr 0.9.5 별도 세션에서 알림 전달, 입력창 사용 중·작업 중·오케스트레이터 없음·워커 없음, 간격 늘리기·상한, 락을 확인했다. cmux 는 cmux 안에서 띄운 프로세스만 접속할 수 있어 바깥에서 자동 시험하지 못했다.
- **watchdog 값을 환경변수로도.** `WATCHDOG_IDLE_SEC`·`WATCHDOG_CHECK_SEC`·`WATCHDOG_MAX_PINGS` 를 환경변수로 줘도 된다(`harness.config` 에 있으면 그 값이 이긴다). 전에는 기본값이 환경변수를 덮어썼다.
- 업데이트 방법: 플러그인을 갱신한 뒤 `install-harness.sh --update`(장치 파일 교체·백업, settings.json 에 PreToolUse 훅 한 줄 추가). 프로젝트 소유 파일은 그대로다.

## 0.6.0 — 2026-12-18

여러 팀이 쓰는 공통 하네스로 키웠다. **규칙 1~39 의 번호와 뜻은 바꾸지 않았다**(프로젝트 문서가 번호로 인용한다). 새 규칙은 40~43 이고, 들어갈 절의 표 끝에 붙였다. **기본 동작도 그대로다** — 설치해도 새 워커가 뜨지 않고, `--dry-run`·`--update`·프로젝트 소유 파일 보존은 0.5.0 과 같다.

- **규칙 40 — simplify.** 구현 → simplify(이번에 바뀐 코드에만, 리뷰 루프 중에는 다시 돌리지 않음) → 리뷰. 원칙 4 의 흐름 줄과 설계 스킬의 표준 루프도 맞췄다.
- **규칙 41·42 — 커밋 후보와 커밋.** 저장소마다 `git status -uall` 목록, 비밀 패턴·1MB 넘는 파일·민감한 이름 검사, 애매한 것은 사용자 확인, 결과는 `.harness/reports/commit-candidates-<날짜>/`. 커밋은 명령으로만, 목록의 파일만 이름으로 `git add`(`-A` 금지), AI 서명·Co-Authored-By 없음, 커밋 뒤 `git show` 로 다시 보기, 푸시는 따로 명령. 틀: `templates/commit-candidates-template.md`.
- **규칙 43 — 조용한 정지 감시.** 새 장치 `.harness/watchdog.sh`: 워커가 살아 있는데 `WATCHDOG_IDLE_SEC` 동안 보고가 없으면 오케스트레이터에게만 알린다(보고 로그에 발신 `watchdog` 한 줄 + 오케스트레이터가 쉬는 중이면 전달). 워커에게는 보내지 않는다. 알림 상한(`WATCHDOG_MAX_PINGS`)과 간격 늘리기(두 배씩, 최대 8배). 세션 어댑터 함수만 쓴다. 사용자나 오케스트레이터가 띄울 때만 돈다.
- **보고 대기 `.harness/wait-report.sh`.** 보고 로그가 기준 줄 수를 넘을 때까지 기다린다(기본 60분, 로그 회전 처리).
- **공통 역할 템플릿.** `.harness/agents/templates/` 에 review·qa·security·release-prep·doc(장치 파일, `--update` 로 갱신). `agents.config.example` 에 주석 줄로만 넣었다(review 는 예전처럼 tab-only 예시 한 줄, Claude 로 쓸 때 바꾸는 법은 주석으로). 주석을 풀고 설치를 다시 돌리면 정의가 그 템플릿으로 생긴다. 이미 있는 `.claude/agents/*.md` 는 여전히 건드리지 않는다. `roster.md` 에 "새 도메인 워커 추가"와 동시 Claude 워커 수(예: 2) 안내를 더했다.
- **비밀 경로 deny 확장.**
  - `harness.config.example` 의 `DENY_PATHS` 기본값을 일반 목록으로 넓혔다(.env 변형, 키·인증서, 앱 서비스 설정, secrets·credentials, 홈 자격증명). Claude Code 권한은 allow 로 deny 에 예외를 낼 수 없어서 `.env.example` 이 읽히도록 `.env.*` 대신 변형을 하나씩 적었다.
  - `merge-settings.py`: 경로마다 `Read`·`Edit` deny 를 넣는다. `DENY_BASH="1"` 이면 `cat`·`head`·`tail`·`less`·`grep` 의 Bash deny 와 `Bash(printenv *)`·`Bash(env)` 도 넣는다. 기존 항목과 순서는 그대로, 없는 것만 뒤에 붙이고, 바꾸기 전 백업, 멱등.
  - 예전 설치에 미치는 영향: `harness.config` 는 프로젝트 소유라 바뀌지 않는다. 설치를 다시 돌리면 기존 `DENY_PATHS` 경로에 `Edit(...)` deny 가 더해진다. `DENY_BASH` 키가 없는 예전 설정은 0 으로 보아 Bash deny 는 넣지 않는다(넣으려면 키를 더한다). 예전 기본값 `Read(./.env.*)` 가 이미 settings.json 에 있으면 `.env.example` 도 계속 막혀 있다 — 병합은 지우지 않으므로 필요하면 손으로 지운다. 또 설치를 다시 돌리면 예전 `DENY_PATHS` 의 `.env.*` 로 `Edit(./.env.*)` 가 더해져 `.env.example` 은 고치지도 못하게 된다. 새 목록을 쓰려면 다시 돌리기 **전에** 프로젝트의 `harness.config` 에서 `DENY_PATHS` 를 새 예시(`harness.config.example`)의 목록으로 바꾸고, settings.json 의 `Read(./.env.*)` 를 손으로 지운다.
- **스택별 규칙 골격** `templates/platform/`: android-kotlin, ios-swift, react-frontend, springboot-rest-api, secure-coding, build-number. 절 제목과 "무엇을 정하나" 한 줄씩만, 결정은 없다.
- **스킬 후보 기록** `references/skill-candidates.md`: 반복 손 절차를 `docs/skills-suggest/<날짜>-<이름>.md` 에 적고, 오케스트레이터가 모아 보고, 승격은 사용자가 정한다. 원칙 7·규칙 26 의 승격 경로에 "스킬"을 이었다(규칙 26 은 번호·뜻 그대로, 한 문장 덧붙임).
- **README 지원 표.** cmux 칸을 "두 팀이 실제 프로젝트에서 cmux 로 운영 중(자동 시험 순서는 cmux 로 돌리지 않음)"으로 고쳤다. "시험함"으로 바꾸지 않았다.
- 장치 14종 → 17종, 설정 16항목 → 18항목(`devices.md`).

## 0.5.0 — 2026-12-07

- **하네스를 넣었다.** 멀티 에이전트로 일하는 규칙과 그 규칙을 지키게 하는 장치.
  - 규칙(항상 적용): `skills/constitution-workflow/references/harness-rules.md` — 원칙 10줄과 규칙 39개. 겹치던 `orchestration.md`·`review-qa.md` 는 같은 말을 되풀이하지 않고 규칙 번호로 가리키게 줄였다.
  - 스킬 둘로 나눴다. `constitution-workflow`(설계 시작: 문서 폴더·CLAUDE.md·헌법·현재 작업 문서 틀, 끝나면 하네스 반영을 한 번만 권하고 멈춘다)와 새 `apply-harness`(하네스 반영: 사용자가 요청할 때만 동작, 설치 전에 에이전트 목록 초안과 깔 파일 목록을 보여 주고 확인을 받는다).
  - 장치(`skills/apply-harness/assets`): 분배·보고 스크립트, 세션 어댑터, 복원 스크립트, 보고 강제 훅, 수신 주입 훅, 설정 예시 3개(harness·agents·services), 에이전트 정의 템플릿과 공통 통신 블록. 설치는 `scripts/install-harness.sh`(--dry-run, 이미 있으면 덮어쓰지 않고 차이만, --update 는 백업 후 교체, settings.json 은 병합).
  - 프로젝트 값(서비스·앱 이름, 포트, 별칭, 모델, 경로, 시험 표식)은 스크립트에 없고 설정 파일로 뺐다.
  - 터미널 도구는 세션 어댑터 한 곳에 모았다. 백엔드는 cmux · tmux · herdr, 도구가 없으면 규칙·로그만 쓰는 files 모드. 지원 상태는 README 의 표.
- **슬래시 명령 3개**: `/radcns-constitution-workflow:init`(설계 시작), `:harness`(하네스 반영), `:status`(상태 확인).
- **RADCNS 세트 규칙에 맞췄다.** 플러그인 이름을 `radcns-constitution-workflow` 로(저장소 이름은 `constitution-workflow-skill` 그대로), 라이선스를 MIT 로, 목록(`radcns-dev`)에 들어간다. 부르는 이름이 `constitution-workflow-skill:constitution-workflow` 에서 `radcns-constitution-workflow:constitution-workflow` 로 바뀌었다.

## 0.4.0 — 2026-12-01

플러그인 이름을 `constitution-workflow-skill` 로, 로컬 마켓플레이스 이름을 `constitution-workflow-skill` 로 바꿨다(스킬만 든 플러그인은 이름 끝에 `-skill`). 작성자 표기를 RADCNS 로. 스킬 내용 변경 없음.

## 0.3.0 — 2026-09-30

범용화. 원본 대비 변경점:
- `iron-rules.md`: 🔒/⚙️ 표시, soft delete 적용 범위를 프로젝트 설정으로, 1인 프로젝트 대안, "정적 클라우드 자격증명"을 "비밀값·자격증명 관리"로 일반화, 미커밋 파일 삭제 포함, 인프라 먼저 묻기·지시 범위에서 멈춤(⚙️) 추가
- `orchestration.md`: 운영 모드 A(상주 워커 세션 + dispatch/report)·B(Claude Code 서브에이전트) 도입. "서브에이전트 직접 spawn 금지"는 모드 A 규칙으로 한정, 모드 B 대응 규칙 추가
- `scaffold.sh`: 기본 최소 구성(빈 헌법 골격 생성 안 함), `--full` 로 이전 골격, 스택명 자유, `.claude/constitution.md` 항상 생성
- `user-preferences.md`·`reference-case.md` → `examples/`(선택 자료)

## 0.2.0 — 2026-09-30

프로젝트 설정 상속 구조 추가 — `.claude/constitution.md` 우선 적용, 🔒 잠금/⚙️ 기본값 구분, 프로젝트 설정 템플릿.

## 0.1.0 — 2026-09-30

원 프로젝트의 문서 템플릿 스킬에서 내용 변경 없이 이관. 범용화 작업 전.
