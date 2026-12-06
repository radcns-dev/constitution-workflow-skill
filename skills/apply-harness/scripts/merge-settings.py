#!/usr/bin/env python3
"""merge-settings.py — 프로젝트 .claude/settings.json 에 하네스 훅과 비밀 경로 deny 를 병합한다.

기존 설정은 그대로 보존한다(키·다른 훅·기존 deny 는 건드리지 않는다). 이미 등록돼 있으면 아무것도 바꾸지 않는다(멱등).
등록하는 것: Stop 훅 2개(enforce-report.sh, orchestrator-inbox.sh Stop), UserPromptSubmit 훅 1개(orchestrator-inbox.sh).
사용: merge-settings.py <프로젝트 루트> [--deny "패턴 패턴 ..."] [--dry-run]
종료 코드: 0 정상(변경 없음 포함) · 1 settings.json 이 JSON 이 아님(건드리지 않고 멈춘다)
"""
import argparse, datetime, json, shutil, sys
from pathlib import Path

HOOKS = [
    ("Stop", 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/enforce-report.sh"', "enforce-report.sh"),
    ("Stop", 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/orchestrator-inbox.sh" Stop', "orchestrator-inbox.sh"),
    ("UserPromptSubmit", 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/orchestrator-inbox.sh" UserPromptSubmit', "orchestrator-inbox.sh"),
]


def deny_rule(p: str) -> str:
    if p.startswith(("**", "/", "~", "./")):
        return f"Read({p})"
    return f"Read(./{p})"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("root"); ap.add_argument("--deny", default=""); ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    path = Path(a.root) / ".claude" / "settings.json"
    existed = path.exists()
    try:
        data = json.loads(path.read_text(encoding="utf-8")) if existed else {}
    except json.JSONDecodeError as e:
        print(f"✗ {path} 이 JSON 이 아니다({e}). 건드리지 않았다. 고친 뒤 다시 실행한다.", file=sys.stderr); return 1
    changes = []
    hooks = data.setdefault("hooks", {})
    for event, command, marker in HOOKS:
        groups = hooks.setdefault(event, [])
        # 같은 스크립트 + 같은 인자가 이미 있으면 등록된 것으로 본다
        last = command.split()[-1]
        present = any(marker in h.get("command", "") and (marker != "orchestrator-inbox.sh" or h.get("command", "").rstrip().endswith(last))
                      for g in groups for h in g.get("hooks", []))
        if not present:
            target = next((g for g in groups if g.get("matcher", "*") == "*" and event == "Stop"), None) if event == "Stop" else next((g for g in groups if "matcher" not in g), None)
            entry = {"type": "command", "command": command}
            if target is None:
                groups.append(({"matcher": "*", "hooks": [entry]} if event == "Stop" else {"hooks": [entry]}))
            else:
                target.setdefault("hooks", []).append(entry)
            changes.append(f"훅 등록: {event} ← {marker}")
    rules = [deny_rule(p) for p in a.deny.split() if p]
    if rules:
        deny = data.setdefault("permissions", {}).setdefault("deny", [])
        for r in rules:
            if r not in deny:
                deny.append(r); changes.append(f"deny 추가: {r}")
    if not changes:
        print("settings.json: 변경 없음(이미 등록됨)"); return 0
    for c in changes:
        print(("  [dry-run] " if a.dry_run else "  ") + c)
    if a.dry_run:
        return 0
    path.parent.mkdir(parents=True, exist_ok=True)
    if existed:
        shutil.copy2(path, str(path) + ".bak-" + datetime.date.today().strftime("%Y%m%d"))
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"settings.json 갱신({'기존 파일은 .bak 으로 백업' if existed else '새로 만듦'})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
