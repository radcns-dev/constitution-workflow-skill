#!/usr/bin/env python3
"""merge-settings.py — 프로젝트 .claude/settings.json 에 하네스 훅과 비밀 경로 deny 를 병합한다.

기존 설정은 그대로 보존한다(키·다른 훅·기존 deny 는 건드리지 않는다). 이미 등록돼 있으면 아무것도 바꾸지 않는다(멱등).
등록하는 것: Stop 훅 2개(enforce-report.sh, orchestrator-inbox.sh Stop), UserPromptSubmit 훅 1개(orchestrator-inbox.sh),
  PreToolUse(Bash) 훅 1개(secret-guard.py — DENY_BASH=1 이고 DENY_PATHS 가 있을 때만 실제로 막는다).
deny: --deny 의 경로마다 Read(...)·Edit(...). --deny-bash 면 경로마다 cat·head·tail·less·grep 의 Bash(...) 와
  Bash(printenv *)·Bash(env)(인자 없는 env 만 — env VAR=값 명령 은 막지 않는다)도 더한다. 기존 항목과 순서는 그대로 두고 없는 것만 뒤에 붙인다.
사용: merge-settings.py <프로젝트 루트> [--deny "패턴 패턴 ..."] [--deny-bash] [--dry-run]
종료 코드: 0 정상(변경 없음 포함) · 1 settings.json 이 JSON 이 아님(건드리지 않고 멈춘다)
"""
import argparse, datetime, json, shutil, sys
from pathlib import Path

HOOKS = [
    ("Stop", 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/enforce-report.sh"', "enforce-report.sh"),
    ("Stop", 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/orchestrator-inbox.sh" Stop', "orchestrator-inbox.sh"),
    ("UserPromptSubmit", 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/orchestrator-inbox.sh" UserPromptSubmit', "orchestrator-inbox.sh"),
    ("PreToolUse", 'python3 "$CLAUDE_PROJECT_DIR/.claude/hooks/secret-guard.py"', "secret-guard.py"),
]
MATCHER = {"Stop": "*", "PreToolUse": "Bash"}   # 없는 이벤트는 matcher 없이 등록


BASH_READERS = ("cat", "head", "tail", "less", "grep")


def deny_path(p: str) -> str:
    """권한 규칙의 경로 부분. 이름만 있으면 ./ 를 붙인다(0.5.0 과 같은 결과)."""
    return p if p.startswith(("**", "/", "~", "./")) else f"./{p}"


def deny_rule(p: str, tool: str = "Read") -> str:
    return f"{tool}({deny_path(p)})"


def bash_tail(p: str) -> str:
    """경로 패턴 → Bash 규칙의 꼬리. Bash 규칙은 gitignore 가 아니라 문자열 비교이고 * 는 아무 글자나 맞는다.
    앞의 ./·**/ 를 떼고, 남은 ** 는 * 로 바꾸고, 앞에 * 를 붙여 어느 경로·옵션·검색어 뒤에 와도 맞게 한다.
    예: **/*.pem → *.pem · .env → *.env · **/secrets/** → *secrets/* · ~/.ssh/** → *~/.ssh/*"""
    q = p
    while q.startswith(("./", "**/")):
        q = q[2:] if q.startswith("./") else q[3:]
    while "**" in q:
        q = q.replace("**", "*")
    return q if q.startswith("*") else "*" + q


def deny_rules(paths, with_bash: bool):
    out = []
    for p in paths:
        out += [deny_rule(p, "Read"), deny_rule(p, "Edit")]
    if with_bash:
        for p in paths:
            out += [f"Bash({c} {bash_tail(p)})" for c in BASH_READERS]
        out += ["Bash(printenv *)", "Bash(env)"]
    seen, uniq = set(), []
    for r in out:
        if r not in seen:
            seen.add(r); uniq.append(r)
    return uniq


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("root"); ap.add_argument("--deny", default=""); ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--deny-bash", action="store_true")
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
            m = MATCHER.get(event)
            target = next((g for g in groups if g.get("matcher", "*") == m), None) if m else next((g for g in groups if "matcher" not in g), None)
            entry = {"type": "command", "command": command}
            if target is None:
                groups.append({"matcher": m, "hooks": [entry]} if m else {"hooks": [entry]})
            else:
                target.setdefault("hooks", []).append(entry)
            changes.append(f"훅 등록: {event} ← {marker}")
    rules = deny_rules([p for p in a.deny.split() if p], a.deny_bash)
    if rules:
        deny = data.setdefault("permissions", {}).setdefault("deny", [])
        added = [r for r in rules if r not in deny]
        deny.extend(added)
        if len(added) > 12:   # 목록이 길면 앞 몇 개와 개수만 보여 준다
            changes += [f"deny 추가: {r}" for r in added[:8]] + [f"deny 추가: … 외 {len(added) - 8}개(Read·Edit·Bash)"]
        else:
            changes += [f"deny 추가: {r}" for r in added]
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
