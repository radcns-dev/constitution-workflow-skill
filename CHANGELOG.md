# Changelog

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
