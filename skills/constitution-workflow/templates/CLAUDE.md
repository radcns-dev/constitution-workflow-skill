# {{PROJECT_NAME}} — {{PROJECT_DESCRIPTION}}

이 문서는 이 저장소에서 작업하는 AI 에이전트를 위한 가이드라인입니다.
**모든 대화 및 문서는 한국어로 작성합니다.**

---

## 프로젝트 개요

{{한 문단 — 무엇을 하는 시스템인지, 누가 쓰는지}}

---

## 작업 방법론

constitution-workflow 스킬(기본값) + **프로젝트 설정 [`.claude/constitution.md`](.claude/constitution.md)**(이 프로젝트의
차이, 우선 적용). 스택·철칙 변경·에이전트 역할·리뷰 블랙리스트는 constitution.md 에서 고친다.

---

## 현재 진행 상황

> 진행 상황·완료 이력·다음 단계는 **`docs/task/active-task.md` 가 정본**입니다.
> (이 파일에 상태를 복사해두면 반드시 낡습니다.)

---

## 아키텍처 · 스택

{{구조 한 문단 — 서비스 구성, 통신 방식}}

> 스택 버전·의존성은 각 앱의 빌드 설정 파일(`build.gradle`/`package.json` 등)이 정본입니다.

### 포트 / 구성

| 항목 | 값 |
|---|---|
| {{서비스명}} | {{포트}} |

---

## 빌드 / 실행

{{표준 실행 명령 — 각 서비스별}}

### 정합성 검사 도구 (`tools/`)

> 작업 전 먼저 실행할 것:
> ```bash
> python3 tools/check-all.py   # 첫 줄 배너가 도구 목록을 알려준다
> ```
> 이 문단에 검사 도구 개수·이름을 적지 않는다 — 정본은 실행 배너다(늘 낡기 쉽다).

---

## 코드 스타일

{{스택별 스타일 규칙 요약, 상세는 `docs/constants/_stack/{{stack}}/`}}

---

## 문서 지도 (docs/)

- **`docs/constants/`** — 헌법(절대 규칙). `business-rules.md`(값 출처 ⑴⑵⑶ 표기),
  `_core/`(PDCA·멀티에이전트·리뷰·git전략), `_patterns/`(재사용 패턴), `_stack/{{stack}}/`
  (스택 규약).
- **`docs/task/`** — PDCA 작업 문서 + `active-task.md`(현재 포인터).
- **`docs/_lessons/`** — 이 프로젝트에서 발생한 실전 교훈.
- `docs/implement_plan.md` — 전체 로드맵.

> 세부 파일 목록은 디렉터리를 직접 탐색해 확인(여기 복사하면 낡습니다).

---

## 작업 흐름 (PDCA)

1. **전체 계획** → `docs/implement_plan.md`
2. **현재 작업 포인터** → `docs/task/active-task.md`
3. **검증** → 리뷰 + QA → P0/P1 즉시 수정
4. **교훈** → `docs/_lessons/` 에 캡처

자세히: `docs/constants/_core/pdca-workflow.md`

---

## 주의사항 (Iron Rules)

전문은 `docs/constants/_core/` 및 이 문서를 만든 스킬의 `references/iron-rules.md` 참고.
요약:

1. **커밋 금지**: 사용자 명시적 명령 없이 자동 커밋/푸시 금지.
2. **배포는 사용자 전담**: 로컬 빌드까지만, 서버 배포는 사용자가 직접.
3. **DB 작업**: DDL 수정 시 ERD 동시 수정, DB 직접조회/변경은 DB 담당 에이전트 경유.
4. **Soft delete**: Hard DELETE 금지, 항상 비활성화 플래그.
5. **에이전트 영역**: 자기 담당 외 침범 금지.
6. **문서 관리**: `docs/WIKI_SCHEMA.md` 규칙 준수.

---

## 멀티 에이전트 운영

에이전트 정의는 `.claude/agents/` 에 배치됩니다. 오케스트레이션 규칙은
`docs/constants/_core/multi-agent.md`(또는 이 프로젝트를 만든 스킬의
`references/orchestration.md`) 참고.
