# 장치 14종과 설정 16항목

`apply-harness` 가 설치하는 장치와, 프로젝트가 채울 설정이다. 규칙 번호는 `../../constitution-workflow/references/harness-rules.md`.

## 장치 (설치되는 곳 → 하는 일 → 대응 규칙)

| # | 장치 | 위치 | 하는 일 | 규칙 |
|---|---|---|---|---|
| 1 | 분배 스크립트 | `.harness/dispatch.sh` | 별칭 → 세션 해석 · 발신자 가드(오케스트레이터만) · 작업 공간 격리 · 대상 생존 확인 · 보고 규칙 푸터 부착 · 긴 지시 파일 전달 · status / check / policy / 서비스 start·stop·health | 1~6, 33 |
| 2 | 보고 스크립트 | `.harness/report.sh` | 작업 공간 격리 · 표준입력 모드 · 영속 로그 먼저 기록 · 송신 락 · 수신자 작업 중이면 붙이지 않음 · 입력창 대기 · 제출 확인 · 종료 코드 | 3, 7, 9~11 |
| 3 | 세션 어댑터 | `.harness/lib/session*.sh` | 터미널 도구 의존을 한 곳에 모음(공통부 + cmux · tmux · herdr · files 백엔드). 붙여넣기 → 안착 관측 → 제출 → 비워짐 확인 | 6, 11 |
| 4 | 보고 강제 훅 | `.claude/hooks/enforce-report.sh` | 턴 종료 때 보고 호출이 없으면 재요청, 2차에 대신 전송. 오케스트레이터·식별 불가는 통과 | 7, 8 |
| 5 | 수신 주입 훅 | `.claude/hooks/orchestrator-inbox.sh` | 오케스트레이터에서만: 안 읽은 보고를 입력 때 주입, 턴 종료 때 1회 차단, 커서 관리 | 11 |
| 6 | 훅 등록 설정 | `.claude/settings.json` | 위 훅 3줄 등록 + 비밀 경로 deny (병합, 기존 설정 보존) | 8, 11, 38 |
| 7 | 에이전트 설정 | `.harness/agents.config` | 별칭 = 세션 이름 = 정의 = 모델 = 강도 = 모드. 주석 처리로 대상 제외 | 30 |
| 8 | 서비스 설정 | `.harness/services.config` | 이름·종류·경로·포트·시작 명령·헬스 URL | 30, 33 |
| 9 | 복원 스크립트 | `.harness/restore.sh` | 설정을 읽어 세션·서비스를 멱등 기동, 선검증(`--preflight`), 모델·강도 주입 | 30~32 |
| 10 | 에이전트 정의 템플릿 | `.harness/agents/` + `.claude/agents/*.md` | 역할·영역·침범 금지 + 한 곳에서 생성되는 공통 통신 블록 | 27 |
| 11 | 통합 검사 러너 | `tools/check-all.py` | 명명 규칙(`check-*.py`)에 맞는 검사 파일 자동 탐색, 종료 코드 계약, 배너 (골격) | 34 |
| 12 | 지시 파일 폴더 | `.harness/tasks/` | 긴 지시와 인계 문서 | 5 |
| 13 | 보고 로그 + 진행판 | `.harness/reports/inbox.log`, `.harness/progress.md` | 영속 보고 기록, 수신 커서, 진행판 | 10, 11, 33 |
| 14 | 규칙 문서 | `.harness/RULES.md` | 규칙 39개의 사본(정본은 플러그인, `--update` 로 갱신) | 전체 |

설치하지 않는 것: 자동 압축 감시(선택 장치, 모델·도구 의존이 커서 제외), 서비스 빌드·배포 스크립트(프로젝트 몫).

## 설정 16항목 → 어디에 적나

| 항목 | 파일·키 |
|---|---|
| 1. 수신자 이름 | `harness.config` ORCH_TAB, ORCH_ALIAS |
| 2. 에이전트 목록 | `agents.config` |
| 3. 서비스 목록 | `services.config` |
| 4. 모델·추론 강도 | `agents.config` 4·5열 |
| 5. 기동 바이너리·보조 서버 구성 | `harness.config` CLAUDE_BIN, CLAUDE_EXTRA_ARGS, ENV_FILE / `agents.config` 7열 |
| 6. 순수 탭 목록 | `agents.config` 6열 `tab-only` |
| 7. 지시 파일 전환 길이 | `harness.config` LONG_MSG_LIMIT, REPORT_LIMIT |
| 8. 대기 시간 | `harness.config` LOCK_WAIT_SEC, INBOX_WAIT_SEC, SUBMIT_RETRIES |
| 9. 로그 회전 크기 | `harness.config` LOG_ROTATE_MB |
| 10. 비밀 경로 deny | `harness.config` DENY_PATHS (설치 때 settings.json 에 병합) |
| 11. 사용자 전담 영역 | `harness.config` USER_ONLY_AREAS (에이전트 정의의 공통 블록에 들어감, `dispatch.sh policy` 로 조회) |
| 12. 배포 예외 | `harness.config` DEPLOY_EXCEPTION |
| 13. 시험 자료 표식 | `harness.config` TEST_MARK_PREFIX, TEST_MARK_EMAIL_DOMAIN |
| 14. 리뷰 정책 목록 | `harness.config` REVIEW_POLICY_FILE (재지적 금지 목록 문서 위치) |
| 15. 검사 대상 경로·기준선 | `harness.config` CHECK_PATHS, CHECK_BASELINE |
| 16. 문서 위치 | `harness.config` DOC_STATE, DOC_LOG, DOC_LESSONS |

터미널 도구(백엔드) 선택은 `harness.config` 의 BACKEND 이고, 17번째 항목이라기보다 환경 설정이다.
