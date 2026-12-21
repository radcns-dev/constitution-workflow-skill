# radcns-constitution-workflow — 헌법 문서 체계와 멀티 에이전트 하네스

헌법(constitution) 문서 체계 · PDCA 작업 루프 · 멀티 에이전트 오케스트레이션을 프로젝트에 적용하는 Claude Code 플러그인이다. 스킬이 둘이다.

| 스킬 | 하는 일 | 부르는 법 |
|---|---|---|
| `constitution-workflow` | **설계 시작.** 문서 폴더, CLAUDE.md, 헌법, 현재 작업 문서 틀을 세운다. 끝나면 하네스 반영을 한 번만 권하고 멈춘다. 멀티 에이전트 규칙(`harness-rules.md`, 원칙 10줄 + 규칙 43개)은 설계 단계부터 항상 적용된다. | 자동(설계·부트스트랩 요청) 또는 `/radcns-constitution-workflow:init` |
| `apply-harness` | **하네스 반영.** 규칙을 지키게 하는 장치(분배·보고 스크립트, 보고 강제·수신 주입 훅, 에이전트·서비스 설정, 복원 스크립트)를 프로젝트에 설치한다. 사용자가 요청할 때만 동작하고, 설치 전에 에이전트 목록 초안과 깔 파일 목록을 보여 주고 확인을 받는다. | "하네스 반영", "하네스 적용", "멀티 에이전트로 진행", "워커 띄워", "apply harness" 또는 `/radcns-constitution-workflow:harness` |

슬래시 명령은 셋이다.

| 명령 | 하는 일 |
|---|---|
| `/radcns-constitution-workflow:init` | 설계 시작(constitution-workflow 스킬) |
| `/radcns-constitution-workflow:harness` | 하네스 반영(apply-harness 스킬). `--update` 를 붙이면 설치된 장치를 새 버전으로 바꾼다(백업 후) |
| `/radcns-constitution-workflow:status` | 상태 확인(읽기 전용): 설치 여부, 백엔드, 에이전트 목록과 생존, 훅 등록, 마지막 보고 |

> 플러그인을 설치해도 하네스 장치는 자동으로 깔리지 않는다. 사용자가 하네스 반영을 요청할 때만, 목록을 확인받은 뒤에 깔린다.

사용 흐름: claude 실행 → 플러그인 설치 → 설계(`init`) → 하네스 반영(`harness`) → 워커 기동.

## 설치

RADCNS 플러그인 목록 `radcns-dev` 에서 받는다. 공개 저장소라 로그인 없이 설치된다.

```
/plugin marketplace add radcns-dev/marketplace
/plugin install radcns-constitution-workflow@radcns-dev
```

묶음 `radcns-all` 로 설치해도 같이 들어온다. 설치나 업데이트 뒤에는 Claude Code 를 새로 시작해야 반영된다.

push 안 한 변경을 써 보려면 받은 폴더를 목록으로 추가한다. 이 저장소의 목록 이름은 플러그인 이름과 같은 `radcns-constitution-workflow` 라 `radcns-dev` 와 겹치지 않는다(같은 플러그인을 두 목록에서 함께 설치하지는 않는다).

```
/plugin marketplace add /path/to/constitution-workflow-skill
/plugin install radcns-constitution-workflow@radcns-constitution-workflow
```

### 이름이 바뀌었다 (0.5.0)

플러그인 이름이 `constitution-workflow-skill` 에서 `radcns-constitution-workflow` 로 바뀌었다(RADCNS 플러그인은 `radcns-<이름>`). 저장소 이름과 스킬 폴더 이름은 그대로다. 부르는 이름은 `constitution-workflow-skill:constitution-workflow` 에서 `radcns-constitution-workflow:constitution-workflow` 로 바뀐다. 예전 이름으로 깔아 둔 것(로컬 폴더 목록 `constitution-workflow-skill` 포함)은 지우고 새 이름으로 설치한다.

```
/plugin uninstall constitution-workflow-skill@constitution-workflow-skill
/plugin marketplace remove constitution-workflow-skill
```

## 하네스 반영 — 무엇이 깔리나

`apply-harness` 가 프로젝트에 설치하는 것(`scripts/install-harness.sh`):

```
<프로젝트>/
├── .harness/
│   ├── dispatch.sh            분배(오케스트레이터만): 별칭 → 세션, 보고 규칙 푸터, 긴 지시는 파일로, status·check·policy, 서비스 start·stop·health
│   ├── report.sh              보고(워커): 로그 먼저 기록, 송신 락, 수신 입력창 확인, 제출 확인
│   ├── restore.sh             설정을 읽어 세션·서비스를 멱등 기동, --preflight 선검증
│   ├── watchdog.sh            조용한 정지 감시(선택 실행): 워커가 살아 있는데 보고가 없으면 오케스트레이터에게만 알림
│   ├── wait-report.sh         보고 로그에 새 줄이 생길 때까지 대기(기본 60분)
│   ├── lib/                   세션 어댑터(공통부 + cmux·tmux·herdr·files 백엔드)
│   ├── harness.config         프로젝트 설정(셸 형식) — 없을 때만 예시에서 만든다
│   ├── agents.config          에이전트 목록: 별칭|세션이름|정의|모델|강도|모드|추가인자
│   ├── services.config        서비스 목록: 이름|종류|경로|포트|시작명령|헬스URL
│   ├── agents/                공통 통신 블록 + 에이전트 정의 템플릿 + templates/(공통 역할: review·qa·security·release-prep·doc)
│   ├── RULES.md               규칙 43개 사본(정본은 플러그인) + 끝에 프로젝트 규칙(갱신해도 보존)
│   ├── tasks/ reports/ logs/  긴 지시 파일, 보고 로그(inbox.log), 서비스 로그
│   └── progress.md            진행판 틀
├── .claude/hooks/             enforce-report.sh(턴 종료 시 보고 강제), orchestrator-inbox.sh(안 읽은 보고 주입),
│                              secret-guard.py(Bash 명령이 비밀 경로를 건드리면 실행 전에 막음)
├── .claude/settings.json      훅 4줄과 비밀 경로 deny(Read·Edit, 선택으로 Bash)를 병합(기존 설정 보존, 바꾸기 전 백업)
├── .claude/agents/*.md        agents.config 의 정의 파일(없는 것만 템플릿에서 — 공통 역할은 역할 템플릿으로)
└── tools/check-all.py         통합 검사 러너 골격(없을 때만)
```

- 이미 있는 장치 파일은 덮어쓰지 않고 차이만 알린다. `--update` 면 백업(`.bak-날짜`) 후 교체한다. 설정 3개·진행판·에이전트 정의는 프로젝트 소유라 `--update` 로도 건드리지 않는다.
- `--dry-run` 은 아무것도 만들지 않고 깔 목록과 settings.json 에 생길 변화만 보여 준다.
- 설치해도 워커는 뜨지 않는다. 공통 역할(리뷰·QA·보안·출시 준비·문서)은 `agents.config` 에 주석 줄로만 들어가고, 감시(`watchdog.sh`)도 사용자나 오케스트레이터가 띄울 때만 돈다.
- 장치 17종과 설정 18항목의 대응은 `skills/apply-harness/references/devices.md`.

### 공통 역할과 확장

- 공통 역할 템플릿은 `.harness/agents/templates/` 에 있다(장치 파일, `--update` 로 갱신). `agents.config` 의 주석 줄(`# qa|qa-agent|qa-agent|||claude|` 등)을 풀고 설치를 다시 돌리면 `.claude/agents/<정의>.md` 가 그 템플릿으로 생긴다. 이미 있는 정의는 건드리지 않는다.
- 도메인 워커(서버·화면·앱 등)는 프로젝트가 정한다. `agents.config` 에 한 줄을 더하고 설치를 다시 돌린 뒤 담당 영역·침범 금지를 채운다(`skills/apply-harness/references/roster.md` "새 도메인 워커 추가").
- 동시에 도는 Claude 워커는 계정 사용량에 맞춰 적게(예: 2) 둔다. `tab-only` 외부 CLI 세션은 세지 않는다.

### 비밀 경로 deny

`harness.config` 의 `DENY_PATHS` 경로마다 `Read(...)`·`Edit(...)` deny 가 settings.json 에 들어간다. `DENY_BASH="1"` 이면 같은 경로를 읽는 `cat`·`head`·`tail`·`less`·`grep` 의 Bash deny 와 `printenv`·인자 없는 `env` deny 도 들어간다(새 설치의 기본값. 키가 없는 예전 설정은 0). Bash deny 는 문자열 비교라 `sh -c` 나 경로 우회까지 막지는 못한다 — 실수 방지용이다.

기본 목록은 `.env` 변형, 키·인증서(`*.pem`·`*.key`·`*.p12`·`*.pfx`·`*.jks`·`*.keystore`·`id_rsa*`·`id_ed25519*`·`*.mobileprovision`), 앱 서비스 설정(`google-services.json`·`GoogleService-Info.plist`), `secrets/`·`credentials*`·`*.secret`, 홈의 자격증명(`~/.ssh`·`~/.aws`·`~/.netrc`·`~/.npmrc`·`~/.docker/config.json`·`~/.config/gh`)이다. Claude Code 권한은 deny 가 allow 보다 앞서 allow 로 예외를 낼 수 없으므로, `.env.example` 이 읽히도록 `.env.*` 대신 흔한 변형(`.env.local`·`.env.dev`·`.env.prod`·`.env.*.local`·`.env.bak*` 등)을 하나씩 적었다.

### 조용한 정지 감시와 보고 대기

- `bash .harness/watchdog.sh` (백그라운드): `WATCHDOG_CHECK_SEC`(기본 120초)마다 보고 로그를 보고, 워커가 살아 있는데 `WATCHDOG_IDLE_SEC`(기본 900초) 동안 보고가 없으면 오케스트레이터에게만 "N분간 보고 없음, 살아 있는 워커: …" 를 알린다. 워커에게는 보내지 않는다(분배는 오케스트레이터만). 연속 알림 간격은 두 배씩 늘고(최대 8배), `WATCHDOG_MAX_PINGS`(기본 40)회면 끝난다. 세션 어댑터 함수만 쓰므로 cmux·tmux·herdr·files 어디서나 같다.
- `bash .harness/wait-report.sh <기준 줄 수>` (백그라운드): 보고 로그가 기준 줄 수를 넘으면 새 줄을 출력하고 끝난다(기본 60분 제한).

## 터미널 도구(백엔드)와 지원 목록

세션 목록, 이름으로 찾기, 붙여넣기, 키 전송, 화면 읽기, 세션 만들기·이름 붙이기·닫기, 작업 공간 식별은 **세션 어댑터 한 곳**(`.harness/lib/session-*.sh`)에 모았다. 분배·보고·복원·훅은 어댑터 함수만 부르고 터미널 도구 명령을 직접 부르지 않는다. 입력창 판정과 제출 확인은 공통부에 한 번만 있다.

`harness.config` 의 `BACKEND` 가 우선이고, `auto` 면 herdr 패널 안(`HERDR_ENV=1`) → cmux → tmux 순으로 지금 안에서 돌고 있는 도구를 감지한다. 시험할 때는 `BACKEND` 를 명시한다(`auto` 는 지금 사용 중인 터미널 도구의 실제 작업 공간을 잡는다). 감지에 실패하거나 지정한 도구를 못 쓰면 **files 모드**로 남고(분배·보고는 `.harness/.sessions/` 의 파일, 세션은 직접 띄움) 이유를 출력한다. 조용히 다른 도구로 바꾸지 않는다.

| OS | cmux | tmux | herdr |
|---|---|---|---|
| macOS | 두 팀이 실제 프로젝트에서 cmux 로 운영 중(자동 시험 순서는 cmux 로 돌리지 않음) | **시험함** | **시험함** |
| Linux | 미지원(cmux 는 macOS 에서 쓰는 도구로 취급, 확인 안 함) | 구현했으나 미시험 | 구현했으나 미시험 |
| Windows | 미지원 | 구현했으나 미시험(WSL 안에서, **Windows 미시험**) | 구현했으나 미시험(**Windows 미시험**) |

필요한 버전과 설치 한 줄:

| 도구 | 시험한 버전 | 설치 |
|---|---|---|
| cmux | 아래 "시험함" 순서는 cmux 로 돌리지 않았다(모의 cmux 로 분배·보고·가드까지만 확인). 대신 두 팀이 실제 프로젝트에서 이 하네스를 cmux 로 운영 중이다 | cmux 앱(macOS) |
| tmux | 3.8, 3.6a (macOS, Homebrew) | `brew install tmux` / `apt install tmux` |
| herdr | 0.9.5 (macOS, Homebrew) | `brew install herdr` · `curl -fsSL https://herdr.dev/install.sh \| sh` · Windows `powershell -ExecutionPolicy Bypass -c "irm https://herdr.dev/install.ps1 \| iex"` ([Windows 문서](https://herdr.dev/docs/windows-beta/)) |

**"시험함"의 범위.** macOS 에서 tmux 3.8 / herdr 0.9.5 로 별도 세션을 만들어 `restore.sh --preflight` → 세션 생성 → `dispatch.sh` 분배 → 워커 `report.sh` 보고 → 오케스트레이터 입력창 전달·`inbox.log` 기록 → 수신 주입 훅 → 보고 강제 훅(1차 block, 2차 자동 보고, 오케스트레이터 통과) → 발신자 가드·작업 공간 격리 거부 → 긴 지시 파일 전달 → 멱등 재설치를 확인했다. 단 워커 쪽은 실제 Claude Code 가 아니라 `❯` 입력줄을 그리는 가짜 TUI 로 시험했다. 실제 Claude Code TUI 와의 조합, herdr 가 인식한 에이전트 상태(`agent_status`)를 쓰는 경로, herdr 의 `agent prompt` 같은 에이전트 전용 명령은 시험하지 못했다.

**0.6.1 에서 더 시험한 것.** tmux 3.6a 와 herdr 0.9.5 의 별도 세션에서 `watchdog.sh` 를 돌렸다: 보고 없음 알림이 로그에 남고 쉬는 오케스트레이터 입력창으로 전달됨, 입력창에 글이 있거나 작업 중이거나 오케스트레이터가 없으면 로그에만 남김, 살아 있는 워커가 없으면 알리지 않음, 간격 두 배 늘리기와 알림 상한, 한 개만 실행(락). 이때 tmux 3.6a 가 `-F` 출력의 탭을 `_` 로 바꿔 tmux 백엔드가 세션을 하나도 못 찾는 문제를 찾아 고쳤다. cmux 는 cmux 안에서 띄운 프로세스만 접속할 수 있어 바깥에서 자동 시험하지 못했다.

**herdr 백엔드가 쓰는 명령**(공식 저장소 v0.9.5 의 소스·`skills/herdr/SKILL.md` 에서 확인한 것만): `herdr pane list|get|send-text|send-keys|read|run|rename|close`, `herdr tab create`. 세션 이름은 패널 라벨이고, 제어는 herdr 패널 안(`HERDR_ENV=1`)에서만 한다. 인식된 에이전트 상태(`working`·`blocked`·`idle`·`done`)가 있으면 작업 중 판정에 쓰고, `unknown` 이면 화면 모양으로 판정한다. 확인하지 못해 구현하지 않은 것: `herdr agent prompt`·`agent wait` 로 전달·대기를 대신하는 경로(우리 제출 확인과 겹치지만 실제 에이전트 세션이 필요해 시험할 수 없었다).

**tmux 백엔드.** 세션 = 창(window)의 활성 패널, 작업 공간 = tmux 세션 이름, `send-keys -l`·`capture-pane`·`new-window -n`·`kill-pane` 을 쓴다. tmux 바깥에서 쓰려면 환경변수 `HARNESS_TMUX_SESSION`(기본 `harness`)의 세션이 이미 있어야 한다. 오케스트레이터 창은 사용자가 만든 것이므로 `rename-window orchestrator-agent` 로 이름을 맞춘다.

### Windows

스크립트가 bash 이므로 **WSL(권장) 또는 Git Bash** 안에서 돌린다. 어느 쪽이 되는지는 시험하지 못했다(**Windows 미시험**).

- tmux 는 Windows 에서 WSL 안에서만 현실적이다. WSL 안에서 Claude Code 와 하네스를 같이 돌린다.
- herdr 는 Windows 네이티브(ConPTY)를 공식 지원한다. 다만 이 하네스의 bash 스크립트가 도는 환경(Git Bash 등)에서 herdr 패널의 환경변수(`HERDR_ENV` 등)와 `herdr` 실행 파일이 보이는지는 확인하지 못했다.
- 줄바꿈: `.gitattributes` 로 `*.sh`·`*.py` 를 LF 로 고정했다. CRLF 로 받은 스크립트는 `bash: $'\r': command not found` 로 죽는다.
- 잠금은 `flock` 이 아니라 `mkdir` 락이라 `flock` 이 없어도 된다. `stat` 은 BSD·GNU 둘 다 처리하고, `python3` 가 없고 `python` 만 있으면 대신 쓴다. `perl` 은 필요하다(Git Bash 에는 있다).

## 필요한 것

`bash`, `python3`(3.8 이상), `perl`. 에이전트 세션 기동에는 `claude`. 터미널 도구(cmux·tmux·herdr)는 없어도 규칙·로그 모드로 쓸 수 있다. `install-harness.sh` 가 끝에 점검해 알려 준다.

## 구조

```
.claude-plugin/        plugin.json, marketplace.json(로컬 시험용 목록)
commands/              init.md, harness.md, status.md
skills/
  constitution-workflow/   SKILL.md · references/(harness-rules.md, skill-candidates.md 포함) · templates/(platform/, commit-candidates-template.md 포함) · scripts/scaffold.sh · examples/
  apply-harness/           SKILL.md · references/(devices.md, roster.md) · scripts/ · assets/(harness/, hooks/)
```

## 프로젝트별 확장 (상속)

프로젝트 루트의 `.claude/constitution.md` 에 **차이만** 적으면 스킬이 먼저 읽고 기본값 위에 덮어쓴다(`constitution-workflow` SKILL.md §0). 🔒 잠금 항목(커밋·배포·추측 금지·삭제 승인·정본 1곳)은 완화할 수 없다. 골격은 `templates/project-constitution.md`.

- 스택별 규칙 골격: `skills/constitution-workflow/templates/platform/`(android-kotlin, ios-swift, react-frontend, springboot-rest-api, secure-coding, build-number). 절 제목과 "무엇을 정하나" 한 줄씩만 있고 결정은 프로젝트가 채운다.
- 커밋 후보 목록 틀: `templates/commit-candidates-template.md`(규칙 41·42).
- 스킬 후보 기록: 반복 손 절차는 `docs/skills-suggest/<날짜>-<이름>.md` 에 적고 승격은 사용자가 정한다(`references/skill-candidates.md`).

## 0.6.0 에서 더한 규칙

규칙 1~39 의 번호와 뜻은 그대로다. 새 규칙은 40 부터다.

| # | 규칙 |
|---|---|
| 40 | 구현 → simplify(이번 변경분만, 리뷰 루프 중에는 다시 안 돌림) → 리뷰 |
| 41 | 커밋 전 커밋 후보 목록(`git status -uall`, 비밀·큰 파일·민감한 이름 검사, 애매한 것은 사용자 확인) |
| 42 | 커밋은 명령으로만, 목록의 파일만 이름으로 `git add`, AI 서명 없음, 커밋 뒤 `git show`, 푸시는 따로 명령 |
| 43 | 조용한 정지 감시 — 오케스트레이터에게만 알림, 상한·간격 늘리기 |

## 라이선스

MIT. `LICENSE` 참고. 이력은 `CHANGELOG.md`.
