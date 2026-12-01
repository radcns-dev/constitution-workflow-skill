# constitution-workflow-skill

헌법(constitution) 문서 체계 · PDCA 작업 루프 · 멀티 에이전트 오케스트레이션을 프로젝트에 적용하는
Claude Code 플러그인(스킬). **이 리포가 정본**이다 — 프로젝트나 사용자 스킬 폴더에 복사본을 두지 않는다.

## 구조

```
.claude-plugin/
  plugin.json          플러그인 메타데이터
  marketplace.json     로컬 마켓플레이스(constitution-workflow-skill) — 이 리포 하나로 설치 가능
skills/constitution-workflow/
  SKILL.md             진입점
  references/          규칙 본문 (문서 계층·오케스트레이션·리뷰/QA·철칙·위키)
  templates/           골격 문서 (project-constitution.md = 프로젝트 설정 골격)
  scripts/             scaffold.sh(기본 최소 / --full / --with-agents), check-all.py 골격
  examples/            선택 자료 (사용자 선호 관찰 기록, 원 사례 요약)
```

## 설치 (Claude Code)

RADCNS 플러그인을 세트로 설치하려면 `radcns-dev` 목록을 추가한다. 다른 플러그인(`writing-style-skill`, `deliverable-docs-skill`, `mem-janitor`)도 같은 목록에서 받는다.

```bash
claude plugin marketplace add radcns-dev/marketplace               # 이미 추가돼 있으면 생략
claude plugin install constitution-workflow-skill@radcns-dev
```

이 저장소만 받아 고치면서 시험할 때는 받은 폴더를 로컬 마켓플레이스(이름은 플러그인과 같은 `constitution-workflow-skill`)로 추가한다.

```bash
claude plugin marketplace add /path/to/constitution-workflow-skill
claude plugin install constitution-workflow-skill@constitution-workflow-skill            # 사용자 범위
# 프로필이 여러 개면 CLAUDE_CONFIG_DIR 별로 한 번씩
```

수정 후 반영: 버전(`plugin.json`, `marketplace.json`)을 올리고 `claude plugin update constitution-workflow-skill@constitution-workflow-skill`.

이름이 바뀌었다(0.4.0): 플러그인 이름이 `constitution-workflow` 에서 `constitution-workflow-skill` 로, 로컬 마켓플레이스 이름이 `lazyraccoon` 에서 `constitution-workflow-skill` 로 바뀌었다. 스킬 폴더 이름(`skills/constitution-workflow`)은 그대로라서 스킬의 전체 이름은 `constitution-workflow:constitution-workflow` 에서 `constitution-workflow-skill:constitution-workflow` 로 바뀐다. 예전 이름으로 설치해 둔 곳은 `claude plugin uninstall constitution-workflow@lazyraccoon` 과 `claude plugin marketplace remove lazyraccoon` 으로 지우고 새 이름으로 설치한다.

## 프로젝트별 확장 (상속)

프로젝트 루트의 `.claude/constitution.md`에 **차이만** 적으면 스킬이 먼저 읽고 기본값 위에 덮어쓴다(SKILL.md §0).
🔒 잠금 항목(커밋·배포·추측 금지·삭제 승인·정본 1곳)은 완화할 수 없다. 골격: `templates/project-constitution.md`.

## 이력

- 0.4.0 (2026-12-01): 플러그인 이름을 `constitution-workflow-skill` 로, 로컬 마켓플레이스 이름을 `constitution-workflow-skill` 로 바꿈(스킬만 든 플러그인은 이름 끝에 `-skill`). 작성자 표기를 RADCNS 로. 스킬 내용 변경 없음.
- 0.3.0 (2026-09-30): 범용화 — ims 원본(32646c5c) 대비 변경점:
  - `iron-rules.md`: 🔒/⚙️ 표시, §4 soft delete 적용 범위를 프로젝트 설정으로, §6 1인 프로젝트 대안, §7 "정적 클라우드 자격증명" → "비밀값·자격증명 관리"로 일반화(role-assume 은 권장), §9 미커밋 파일 삭제 포함, §10 인프라 먼저 묻기·§11 지시 범위에서 멈춤(⚙️) 추가
  - `orchestration.md`: 운영 모드 A(상주 워커 세션 + dispatch/report)·B(Claude Code 서브에이전트) 도입. "서브에이전트 직접 spawn 금지"는 모드 A 규칙으로 한정, 모드 B 대응 규칙 추가
  - `scaffold.sh`: 기본 최소 구성(빈 헌법 골격 생성 안 함), `--full` 로 이전 골격, 스택명 자유, `.claude/constitution.md` 항상 생성, `docs/aws`·`docs/template` 생성 중단
  - `user-preferences.md`·`reference-case.md` → `examples/`(선택 자료)
  - SKILL.md·directory-layout·templates(CLAUDE.md, project-constitution.md) 갱신. 나머지 references 본문(리뷰/QA·위키·헌법 계층)은 원문 유지
- 0.2.0 (2026-09-30): 프로젝트 설정 상속 구조 추가 — `.claude/constitution.md` 우선 적용, 🔒 잠금/⚙️ 기본값 구분, 프로젝트 설정 템플릿
- 0.1.0 (2026-09-30): `00.IDEATAGS/ims-project/docs/template/skill/constitution-workflow`(커밋 32646c5c)에서 내용 변경 없이 이관. 범용화 작업 전.
