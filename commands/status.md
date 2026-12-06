---
description: 하네스 상태 확인 — 설치 여부, 백엔드, 에이전트 목록과 생존, 훅 등록, 마지막 보고(읽기 전용)
allowed-tools: Bash
---

하네스 상태를 확인한다. 읽기 전용이라 아무것도 만들거나 고치지 않는다.

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/apply-harness/scripts/harness-status.sh" "$PWD"
```

결과를 그대로 보여 주고, ✗ 항목이 있으면 무엇을 확인해야 하는지만 짧게 안내한다(고치는 일은 사용자가 시킬 때). 설치 안 됨이면 `/radcns-constitution-workflow:harness` 로 반영할 수 있다고 알린다. 워커가 더 필요하면 `bash .harness/restore.sh`, 상세 상태는 `bash .harness/dispatch.sh status`.
