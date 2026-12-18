---
name: apply-harness
description: 프로젝트에 멀티 에이전트 하네스(분배·보고 스크립트, 보고 강제·수신 주입 훅, 에이전트·서비스 설정, 복원 스크립트)를 설치한다. 사용자가 명시적으로 요청할 때만 쓴다 — "하네스 반영", "하네스 적용", "하네스 설치", "멀티 에이전트로 진행", "워커 띄워", "apply harness". 설계만 하거나 헌법·문서 체계를 세울 때는 쓰지 않는다(그건 constitution-workflow). 파일을 자동으로 깔거나 세션을 띄우지 않고, 목록을 보여 주고 확인받은 뒤에만 실행한다.
---

# apply-harness — 하네스 반영

멀티 에이전트(오케스트레이터 + 워커)로 일하기 위한 **장치**를 프로젝트에 설치한다. 규칙 자체(`constitution-workflow/references/harness-rules.md`, 43개 — 1~39 는 0.5.0 번호 그대로)는 설계 단계부터 항상 적용되고, 이 스킬은 그 규칙을 어겨도 막아 주는 스크립트·훅을 까는 일이다. 장치 17종과 설정 18항목은 `references/devices.md`.

## 반드시 지킬 것

- **사용자가 요청할 때만 동작한다.** 설계가 끝났다는 이유로 스스로 시작하지 않는다.
- **설치 전에 확인을 받는다.** 아래 1~2단계 결과(에이전트 목록 초안, 깔 파일 목록)를 보여 주고 "이대로 설치할까요" 를 묻는다. 확인 없이 `install-harness.sh` 를 실제 실행하지 않는다(`--dry-run` 은 확인 전에 해도 된다).
- **세션을 자동으로 띄우지 않는다.** 복원 스크립트(`restore.sh`)는 5단계에서 사용자가 하라고 할 때만 돌린다.
- 이미 있는 파일은 덮어쓰지 않는다. 차이만 알리고, 바꾸려면 사용자가 `--update` 를 승인한다.
- 특정 프로젝트의 이름·경로·별칭·포트를 장치 스크립트에 넣지 않는다. 프로젝트 값은 전부 `.harness/` 의 설정 파일에 둔다.

## 절차

1. **설계 문서 읽기.** 프로젝트의 `CLAUDE.md`, `.claude/constitution.md`, `docs/constants/` 의 스택·영역·에이전트 역할 절을 읽는다. 없으면 사용자에게 영역(서비스·앱·담당)을 묻는다.
2. **에이전트 목록 초안 제안.** 영역마다 구현 워커 하나(서비스가 여럿이어도 역할은 통합, 규칙 27)와 필요하면 리뷰어·QA·보안·출시 준비·문서 담당을 제안한다(공통 역할 템플릿이 있다). 동시에 도는 Claude 워커는 적게(예: 2) 잡는다. 형식은 `agents.config` 한 줄(별칭|세션 이름|정의파일|모델|추론강도|모드|추가인자). 기준은 `references/roster.md`. 서비스 목록 초안(`services.config`)도 같이 제안한다.
3. **설치 계획 보여 주기.** `bash <스킬>/scripts/install-harness.sh --target <프로젝트 루트> --dry-run` 결과(깔 파일, 건드리지 않는 파일, settings.json 에 생길 변화)와 위 초안을 보여 주고 확인을 받는다.
4. **설치.** 확인을 받으면 `--dry-run` 을 빼고 실행한다. 이미 설치돼 있으면 차이만 알려 주고, 사용자가 원하면 `--update`(백업 후 교체).
5. **설정 채우기 안내.** `.harness/harness.config`(수신자 이름, 백엔드, 대기 시간, deny 목록, 사용자 전담 영역, 시험 자료 표식 등), `agents.config`, `services.config` 를 확인받은 초안으로 채운다. `.claude/agents/*.md` 의 역할·담당 영역·침범 금지를 설계 문서에 맞춰 채운다(공통 통신 블록은 이미 들어 있다 — 손으로 복제하지 않는다).
6. **훅 선검증.** `bash .harness/restore.sh --preflight` 를 통과시킨다(설정 유효성, 스크립트·훅 구문, settings.json 훅 등록). 훅은 세션 시작 때 로드되므로 기동 **전에** 고친다(규칙 32).
7. **워커 기동.** 사용자가 하라고 하면 `bash .harness/restore.sh`(멱등). 터미널 도구가 없으면 규칙·로그 모드(files 백엔드)로 남는다고 알리고, 세션은 직접 띄우게 한다.
8. **끝.** 쓰는 법(`.harness/dispatch.sh <별칭> "작업"`, `.harness/dispatch.sh status`, 필요하면 조용한 정지 감시 `bash .harness/watchdog.sh` 백그라운드 실행)을 한 번 알리고 멈춘다. 감시도 사용자나 오케스트레이터가 띄울 때만 돈다. 첫 작업 분배는 사용자 지시를 기다린다.

## 터미널 도구(백엔드)

cmux · tmux · herdr 를 지원한다. `harness.config` 의 `BACKEND` 가 우선이고 `auto` 면 herdr 패널 안 → cmux → tmux 순으로 감지한다. 감지 실패면 규칙·로그 모드로 남고 이유를 알린다. 지원 상태·필요 버전·Windows 실행 환경은 플러그인 README 의 지원 목록 표.

## 스크립트 요약

- `scripts/install-harness.sh [--target] [--dry-run] [--update] [--no-agent-defs] [--no-check]` — 설치. 프로젝트 소유 파일(설정 3개, progress.md, 에이전트 정의, tools/check-all.py)은 없을 때만 만든다.
- `scripts/merge-settings.py` — `.claude/settings.json` 에 훅 4줄(보고 강제·수신 주입 2·비밀 경로 명령 가드)과 비밀 경로 deny(경로마다 Read·Edit, `DENY_BASH=1` 이면 Bash 읽기 명령·printenv·env 도)를 병합(기존 설정·순서 보존, 바꾸기 전 백업, 멱등).
- `assets/` — 프로젝트로 복사되는 원본(`harness/`, `hooks/`). `harness/watchdog.sh`(조용한 정지 감시), `harness/wait-report.sh`(보고 대기), `harness/agents/templates/`(공통 역할 템플릿)도 여기 있다.
