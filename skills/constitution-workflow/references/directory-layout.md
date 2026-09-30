# 표준 디렉토리 레이아웃

`scripts/scaffold.sh` 가 생성하는 트리와 각 위치의 용도. 스택에 종속되지 않는 **문서/프로세스
계층만** 다룬다 — 실제 앱 코드 스켈레톤(예: Spring+Vue 코드 자체)은 이 스킬의 범위 밖이다
(필요하면 별도의 스택별 부트스트랩 스킬과 조합해서 쓴다).

## 트리

범례: (기본) = 기본 실행으로 생성 · (full) = `--full` 일 때만 · (agents) = `--with-agents` 일 때만 · (수동) = 스캐폴드가 만들지 않음

```
{PROJECT_ROOT}/
├── CLAUDE.md                        ← 에이전트 안내서(수치·진행상태 없음, "어디를 보면
│                                        되는지"만 — templates/CLAUDE.md 골격) (기본)
├── .claude/
│   ├── constitution.md              ← 프로젝트 설정: 스킬 기본값 덮어쓰기(SKILL.md §0) (기본)
│   └── agents/                      ← 역할 정의 — 모드 B 워커 (agents)
├── docs/
│   ├── README.md                    ← 위키 인덱스(홈)
│   ├── WIKI_SCHEMA.md               ← 위키 운영 규칙(templates/WIKI_SCHEMA.md 골격)
│   ├── log.md                       ← 시계열 변경 이력(빈 파일로 시작)
│   ├── implement_plan.md            ← 전체 로드맵(Phase 섹션 단위) (수동)
│   ├── constants/                   ← 헌법 (full)
│   │   ├── business-rules.md        ← 업무 규칙 색인(templates/business-rules.md 골격)
│   │   ├── _core/                   ← T1: PDCA/멀티에이전트/리뷰/git전략/QA위생
│   │   ├── _patterns/               ← T1: 재사용 코드 패턴(스택 무관 개념만, 빈 상태로 시작)
│   │   └── _stack/{stack}/          ← T2: --stack 인자로 선택한 스택 팩(placeholder 치환됨)
│   ├── task/
│   │   └── active-task.md           ← 현재 작업 포인터(templates/active-task-template.md 골격)
│   ├── _lessons/
│   │   └── README.md                ← 교훈 색인(빈 상태로 시작)
│   ├── raw/
│   │   └── data/                    ← 원천 자료(불변) (full — 기본은 자료가 생길 때 수동 생성)
│   ├── database/
│   │   ├── ddl/                     ← 마이그레이션 파일
│   │   └── erd/                     ← ERD 문서
│   ├── design/                      ← 설계·UI 규칙 (수동)
│   └── infra/                       ← 서버·클라우드 구성 (수동)
├── tools/
│   ├── README.md                    ← 검사 도구 사용법 안내(빈 상태 — 도구 생기면 채움)
│   └── check-all.py                 ← 자동탐색 러너 골격(`tools/check-*.py` 를 glob 해
│                                        subprocess 로 실행, 새 도구 추가 시 등록 불필요)
└── (모드 A 인프라)                   ← dispatch/report 스크립트 디렉토리 (수동 — 아래 참고)
```

> ⚠️ 정정(2026-09-30): 이전 판은 기본 실행에서 헌법 골격(`_core/*` 빈 파일 등)과 `docs/aws/`·`docs/template/`
> 까지 만들었다. 실제로 쓰지 않는 빈 템플릿이 쌓여 곧바로 정리해야 하는 일이 생겨, 기본은 최소 구성으로 바꾸고
> 골격은 `--full` 로 옮겼다. `docs/aws/`·`docs/template/` 은 만들지 않는다.

## 모드 A 오케스트레이션 인프라는 생성하지 않는다

상주 워커 세션용 스크립트(dispatch/report 메커니즘, 에이전트 기동 설정 등)는 **프로젝트별
인프라**(실행 환경·CLI 도구 구성에 강하게 묶여 있음)라 스캐폴딩 대상이 아니다.
`scaffold.sh` 는 만들지 않고, 실행 요약에 안내만 한다. 모드 B(Claude Code 서브에이전트)는
`--with-agents` 로 `.claude/agents/` 골격을 만들면 된다 — `orchestration.md` 참고.

## 에이전트 정의 골격 (`.claude/agents/`, 선택 플래그)

`--with-agents` 류 플래그를 줬을 때만 생성한다. 표준 구조:

```markdown
---
description: 한 줄 설명
model: {opus|sonnet|haiku}
tools: All tools
---

# {Agent Name}

## 역할
{역할 정의}

## 담당 영역
- {파일/폴더 경로}

## 침범 금지
- {다른 담당 영역}

## 작업 흐름
1. ...

## 보고 규칙
- 완료: report "[{Agent} 완료] ..."
- 실패: report "[{Agent} 실패] ..."
```

역할 목록(기본 세트, 필요에 따라 증감): `orchestrator`, `db`, `api`(또는 backend),
`fe`(또는 frontend), `qa`, `doc`, `review`. 선택: `design`, `lambda`/인프라.

## `tools/check-all.py` 러너 골격

핵심 동작만(상세 구현은 프로젝트가 채움):

```python
#!/usr/bin/env python3
"""통합 검사 러너 — tools/check-*.py 를 자동탐색해 순서대로 실행한다.
새 검사 도구를 추가해도 이 파일을 고칠 필요가 없다(자기 자신은 제외).
"""
import glob, subprocess, sys, os

def main():
    here = os.path.dirname(os.path.abspath(__file__))
    tools = sorted(
        p for p in glob.glob(os.path.join(here, "check-*.py"))
        if os.path.basename(p) != os.path.basename(__file__)
    )
    print(f"[통합 검사 러너] {len(tools)}종 자동탐색 "
          f"({', '.join(os.path.basename(t)[6:-3] for t in tools)})")
    if not tools:
        print("검사 도구가 아직 없습니다 — tools/check-*.py 를 추가하세요.")
        return 0
    failed = []
    for t in tools:
        rc = subprocess.run([sys.executable, t], cwd=here).returncode
        if rc not in (0, 4):  # 4 = SKIP(환경 부족, 실패 아님)
            failed.append(os.path.basename(t))
    if failed:
        print(f"❌ 문제 있음: {', '.join(failed)}")
        return 1
    print(f"✅ {len(tools)}종 전부 통과")
    return 0

if __name__ == "__main__":
    sys.exit(main())
```

새 검사 도구를 만드는 기준·오탐 판단 기준은 `constitution-tree.md` §5 참고 — **"매칭되면
항상 결함"인 것에만 게이트를 건다.**

## 스택 팩 (`--stack`)

스택명은 자유(소문자·숫자·하이픈)다. `--full` 일 때 `_stack/{스택명}/` 에 API 규약·FE 규약·DB 규약·
보안 코딩 골격(빈 헤더)을 만든다. 스택 선택과 규약 요약은 `.claude/constitution.md` 의 `스택` 섹션에 적는다.

| 값 예 | 의미 |
|---|---|
| `spring-vue` | Spring Boot + Vue |
| `python-vue` | Python(FastAPI 등) + Vue |
| `flutter` | Flutter 앱 |
| `none` | `_stack/` 을 만들지 않음(스택 무관, 또는 나중에 직접 추가) |

## placeholder

스캐폴딩된 골격 파일 안에는 다음 placeholder 가 남아있을 수 있다 — 프로젝트를 시작할 때
직접 채운다(`scaffold.sh` 의 치환 인자로도 일부 자동 채움 가능):

```
{{PROJECT_NAME}}   {{PROJECT_DESCRIPTION}}   {{DB_SCHEMA}}   {{STACK}}
```

## 관련
- `../SKILL.md` · `constitution-tree.md` · `../scripts/scaffold.sh`
