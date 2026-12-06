---
description: 설계 시작 — 헌법 문서 체계·CLAUDE.md·현재 작업 문서 틀을 세운다(constitution-workflow 스킬)
argument-hint: "[프로젝트 설명 또는 옵션]"
---

`radcns-constitution-workflow:constitution-workflow` 스킬을 Skill 도구로 불러 그 절차대로 설계를 시작한다. 받은 인자: `$ARGUMENTS`

- 이 명령은 **설계 시작**까지만 한다(문서 폴더 · CLAUDE.md · 헌법 · 현재 작업 문서 틀).
- 하네스(분배·보고 스크립트, 훅)는 이 명령이 깔지 않는다. 설계가 끝났을 때 영역이 둘 이상이거나 며칠짜리 작업이면 하네스 반영(`/radcns-constitution-workflow:harness`)을 한 번 권하고 멈춘다.
