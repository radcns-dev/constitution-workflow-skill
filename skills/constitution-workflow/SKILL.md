---
name: constitution-workflow
description: 헌법(constitution) 기반 문서 체계·PDCA 워크플로·멀티 에이전트(orchestrator) 오케스트레이션 작업 방식을 설계하고 문서 틀을 세운다(설계 시작 — 분배·보고 스크립트나 훅은 설치하지 않는다. 그건 apply-harness). 새 프로젝트를 이 방식으로 부트스트랩할 때, 기존 프로젝트를 이 방식으로 온보딩할 때, 또는 기능 하나를 "구현→simplify→리뷰 루프→QA→문서" 순서로 진행할 때 사용. 트리거: 헌법, constitution, PDCA, 멀티에이전트, multi-agent, orchestrator, 오케스트레이터, 프로젝트 부트스트랩, bootstrap project, 디렉토리 구조, directory structure, business-rules, active-task
---

# Constitution Workflow

여러 프로젝트에서 검증된 작업 방식 — **"헌법(constitution) 문서 체계 + PDCA 사이클 +
멀티 에이전트 오케스트레이션"**을 하나로 묶은 스킬. 특정 스택에 종속되지 않는다(Spring+Vue,
Python+Vue, Flutter 등 어떤 스택이든 문서·프로세스 layer 는 동일). 스택·철칙·에이전트 구성처럼
프로젝트마다 다른 부분은 §0 의 프로젝트 설정으로 덮어쓴다.

## 0. 프로젝트 설정 먼저 읽기 (상속 구조)

이 스킬은 **범용 기본값**이다. 프로젝트 루트에 **`.claude/constitution.md`**(프로젝트 설정)가 있으면
**작업 전에 반드시 먼저 읽고**, 아래 규칙으로 합친다.

1. **우선순위**: 프로젝트 설정 > 이 스킬의 기본값. 충돌하면 프로젝트 설정을 따른다.
2. **🔒 잠금 항목은 완화할 수 없다** — 프로젝트는 더 엄격하게 만들 수만 있다. 프로젝트 설정이 잠금
   항목을 완화하려 하면 따르지 말고 사용자에게 알린다.
   - 커밋·푸시는 사용자의 명시적 명령이 있을 때만
   - 서버 배포는 사용자 전담
   - 추측 금지·실측 우선·틀리면 "⚠️ 정정" 기록
   - 되돌릴 수 없는 삭제는 사용자 승인 후에만
   - 정본은 한 곳, 나머지는 링크
3. **바꿀 수 있는 항목**(프로젝트 설정의 표준 섹션 — 형식은 `templates/project-constitution.md`):
   `스택` · `디렉토리 구조` · `철칙 추가/변경/제외`(잠금 항목 제외) · `에이전트 역할` ·
   `리뷰 정책 블랙리스트` · `루프 변경` · `문서 위치` · `검사 도구`
4. 프로젝트 설정에 **없는 항목은 이 스킬의 기본값**을 그대로 쓴다.
5. 프로젝트 설정이 없으면 기본값만으로 동작하고, 온보딩 시 `templates/project-constitution.md`로 만들 것을 제안한다.

## 하네스 규칙 (항상 적용)

멀티 에이전트로 일하는 프로젝트라면 설계 단계부터 `references/harness-rules.md` 의 원칙 10줄과 규칙 43개를 따른다(1~39 는 0.5.0 번호 그대로, 40~43 추가). 장치(스크립트·훅)를 깔았든 안 깔았든 규칙은 같다. 장치를 까는 일은 이 스킬의 범위가 아니다 — 사용자가 하네스 반영을 요청할 때 `apply-harness` 스킬이 한다.

## 언제 쓰나

1. **새 프로젝트 부트스트랩** — 빈 저장소에서 `.claude/constitution.md`(프로젝트 설정) · `docs/task/`(PDCA)
   · `tools/`(정합성 검사) 구조를 세울 때. 필요하면 `docs/constants/`(헌법 골격) · `.claude/agents/`(에이전트)까지.
   → `scripts/scaffold.sh` 로 멱등 생성(기본은 최소 구성, `--full`·`--with-agents` 선택 — `references/directory-layout.md`).
2. **기존 프로젝트 온보딩** — 이미 코드가 있는 저장소에 이 문서 체계를 도입할 때.
   → `references/constitution-tree.md` 로 기존 규칙 문서를 T1/T2/T3 로 분류해 이관.
3. **기능 하나를 루프로 진행** — "구현 → simplify(이번 변경분만) → 리뷰 루프(최대 R5) → 통합 QA 1회 → 문서 →
   (사용자 명시 시) 커밋"의 표준 사이클을 그대로 따를 때.

## 핵심 원칙 (5~6개)

1. **정본은 하나, 나머지는 링크** — 같은 사실을 두 문서에 다른 말로 적지 않는다. 값이
   바뀌면 정본 문서 하나만 고치고 참조 문서는 링크만 유지한다.
2. **지침 근거(⑴⑵⑶)와 시스템 설계를 항상 구분해 표기한다** — "왜 이 값인가"를 물었을 때
   "규정이 그렇게 정해서"와 "우리가 그렇게 설계해서"를 절대 섞어 쓰지 않는다.
3. **오케스트레이터는 dispatch 만, 워커는 report 만** — 작업 분배는 항상 오케스트레이터 경유,
   완료·실패·차단은 항상 report 로 보고, 워커끼리 직접 지시하지 않는다. 운영 모드(A: 상주 워커 세션 /
   B: Claude Code 서브에이전트)는 프로젝트 설정에서 고른다 — `references/orchestration.md`.
4. **추측 금지, 실측 우선** — 확인 안 된 값은 "확인 불가"로 명시한다. 틀렸으면 지우지 않고
   "⚠️ 정정(날짜)"로 경위를 남긴다(과거 판단이 왜 틀렸는지가 다음 실수를 막는 자산이다).
5. **커밋·배포는 사용자의 명시적 명령이 있을 때만** — 빌드 성공·리뷰 통과는 커밋 사유가
   아니다. "커밋 대기" 상태로 보고하고 대기한다.
6. **교훈은 승격 경로를 탄다** — 한 번의 실수(lesson) → 일반화되면 재사용 패턴(pattern) →
   기계로 강제할 수 있으면 검사 도구(`tools/check-*.py`) 게이트. 반복되는 손 절차는 스킬 후보로
   적고 승격은 사용자가 정한다(`references/skill-candidates.md`). 사람 기억에 의존하는 규칙은
   결국 깨진다.

## 표준 루프

```
DB(스키마) → API → FE 구현
    ↓
simplify 1회(이번에 바뀐 코드에만 — 리뷰 루프 중에는 다시 돌리지 않음, 하네스 규칙 40)
    ↓
리뷰 루프(최대 R5, P0/P1 없을 때까지 반복) — APPROVED 되면 "커밋 대기"로 멈춤
    ↓
통합 QA 1회(리뷰 통과 후에만 — 중간 QA 반복 금지)
    ↓
문서 갱신(active-task.md 최신 블록 + docs/log.md 이력 + 필요 시 lesson)
    ↓
커밋 후보 목록(하네스 규칙 41) → 사용자 명시 지시가 있을 때만 커밋(규칙 42)
```

## 설계가 끝났을 때

헌법·CLAUDE.md·현재 작업 문서 틀이 세워지면 마무리하면서 **한 번만** 이렇게 안내하고 멈춘다: 영역이 둘 이상이거나 며칠짜리 작업이면 하네스 반영(분배·보고 스크립트, 보고 강제 훅, 에이전트·서비스 설정, 복원 스크립트)을 요청할 수 있다. 사용자가 요청하기 전에는 스스로 설치하지 않고, 같은 안내를 반복하지 않는다. 요청하면 `apply-harness` 스킬(`/radcns-constitution-workflow:harness`)이 맡는다.

## 철칙 (한 줄씩 — 상세는 `references/iron-rules.md`)

🔒 = 잠금(완화 불가) · ⚙️ = 기본값(프로젝트 설정으로 변경·제외 가능)

- ⚙️ 모든 대화·문서는 한국어.
- 🔒 `git commit`/`git push`는 사용자의 명시적 명령 없이 절대 실행하지 않는다.
- 🔒 서버 배포는 사용자 전담(로컬 빌드까지만 자동화 대상).
- ⚙️ Soft delete(`del_yn`) only — Hard `DELETE` 금지.
- ⚙️ DDL 변경 시 ERD 동시 수정, 이미 적용된 마이그레이션은 수정하지 않고 새 버전으로.
- ⚙️ DB 변경은 DB 담당 에이전트 경유(다른 에이전트가 직접 만지지 않는다).
- ⚙️ 정적 클라우드 자격증명 금지 — 프로필 role-assume 방식만.
- 🔒 추측 금지, 실측 우선, 틀리면 정정 기록.
- 🔒 되돌릴 수 없는 삭제는 사용자 승인 후에만.
- ⚙️ 인프라·외부 자원(DB·서버 위치, 서버 자원, 외부 서비스)은 먼저 묻는다.
- ⚙️ 지시 범위("설계"·"구조 정리" 등)의 끝에서 멈추고 보고한다.

## 파일 안내

- **`references/constitution-tree.md`** — 헌법 문서 계층(T1/T2/T3), 값 출처(⑴⑵⑶) 표기,
  "✅ 결정됨"/"⚠️ 정정" 스탬프 규칙, 정본 1곳 원칙, 승격 경로.
- **`references/harness-rules.md`** — 하네스 규칙(항상 적용): 원칙 10줄 + 규칙 43개(통신·분배, 보고, 리뷰, QA, 커밋·배포, 문서·기록, 기억·정의, 점검·복구, 검사 도구, 권한·안전). 다른 참고 문서가 이 번호를 인용한다. 1~39 는 번호를 바꾸지 않고 새 규칙은 40 부터 붙인다.
- **`references/orchestration.md`** — 운영 모드 A/B, 오케스트레이터·워커 역할 분리, dispatch/report 규칙,
  역할 분담(DB/API/FE/QA/문서/리뷰/디자인/인프라), 실전에서 반복된 함정들.
- **`references/review-qa.md`** — P0~P3 판정, 리뷰 루프(최대 R5), QA 운영 규칙, 자리 비움
  모드(사용자 응답 없을 때 진행 기준).
- **`references/iron-rules.md`** — 절대 규칙 전문(위 "철칙"의 근거·예외·자주 하는 실수 표).
- **`references/wiki-lessons.md`** — 문서 저장소를 위키로 운영하는 3계층 구조, lesson 작성
  형식, 색인·이력 관리.
- **`references/skill-candidates.md`** — 반복 손 절차를 스킬 후보로 적는 법(`docs/skills-suggest/`), 승격은 사용자 결정.
- **`references/directory-layout.md`** — 표준 디렉토리 트리와 각 위치의 용도, `scaffold.sh`
  가 생성하는 것과 생성하지 않는 것의 경계.
- **`templates/project-constitution.md`** — 프로젝트 설정(`.claude/constitution.md`) 골격. §0 참고.
- **`templates/`** — 빈 골격 문서(값 없이 구조만): `CLAUDE.md`, `business-rules.md`,
  lesson, dispatch 메시지, report 메시지, `active-task.md`, `WIKI_SCHEMA.md`, 커밋 후보 목록(`commit-candidates-template.md`, 규칙 41·42).
- **`templates/platform/`** — 스택별 규칙 골격(android-kotlin, ios-swift, react-frontend, springboot-rest-api,
  secure-coding, build-number). 절 제목과 "무엇을 정하나" 한 줄씩만 있고 결정은 없다. `_stack/{stack}/` 을 채울 때 쓴다.
- **`scripts/scaffold.sh`** — 신규 프로젝트 루트에서 실행하는 멱등 생성기. 기본은 최소 구성(빈 템플릿
  안 만듦), `--full` 로 헌법 골격까지, `--with-agents` 로 `.claude/agents/` 골격, `--stack <이름>` 으로
  스택 팩(자유 이름), `--dry-run` 미리보기. 상세는 `references/directory-layout.md`.
- **`examples/`**(선택) — `user-preferences.md`(한 사용자의 협업 선호 관찰 기록 — 새 사용자는 관찰 후
  다시 채울 것), `reference-case.md`(이 스킬이 나온 원 사례 요약).

## 참고 사례

이 스킬은 다중 테넌트 공공기관 관리 시스템 실제 프로젝트에서 검증된 방식을 일반화한
것이다 — 프로젝트 고유값(테넌트명·포트·패키지명·업무 도메인 용어 등)은 전부 제거했다.
그 프로젝트의 구체적 사례가 필요하면 `examples/reference-case.md` 참고(선택).
