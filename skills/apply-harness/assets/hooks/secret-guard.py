#!/usr/bin/env python3
"""secret-guard.py — PreToolUse(Bash) 훅. 명령이 비밀 경로를 건드리면 실행 전에 막는다(규칙 17 보강, 0.6.1 · 0.6.2 에서 실제 파일만 보도록 좁힘).

왜: settings.json 의 Bash(...) deny 는 명령 글자를 맞춰 보는 방식이라 cat·grep 처럼 목록에 있는 명령만 막는다.
  sed·awk·python·source·cp 처럼 다른 명령으로 같은 파일을 읽으면 그대로 통과한다. 이 훅은 명령 이름과 상관없이
  명령 안의 경로 조각을 harness.config 의 DENY_PATHS 와 맞춰 본다.
켜지는 조건: harness.config 의 DENY_BASH="1" 이고 DENY_PATHS 가 비어 있지 않을 때. 아니면 아무것도 하지 않는다
  (DENY_PATHS 를 일부러 비워 둔 프로젝트는 영향 없음).
막는 방법: 종료 코드 2 + 이유(stderr). Claude Code 는 그 도구 호출을 실행하지 않고 이유를 에이전트에게 보여 준다.
  권한 확인을 끈 모드(--dangerously-skip-permissions)에서도 훅은 돈다.
읽혀도 되는 것: .env.example 같은 예시 파일은 DENY_PATHS 에 없으므로 막히지 않는다.
실제로 있는 파일만 본다(0.6.2): 경로 조각이 가리키는 파일·폴더가 실제로 있을 때만 막는다. 기준 폴더는 작업 폴더·프로젝트 루트·
  명령 안의 cd 대상이다. 그래서 코드 속 문자열이나 grep 패턴에 '.env' 글자만 있고 그 자리에 파일이 없으면 통과한다.
  없는 파일을 새로 만드는 명령(cp x .env 등)도 통과한다. 이미 있는 비밀 파일을 덮어쓰거나 읽는 것은 막는다.
한계(실수 방지용): 변수·문자열 조립(f=".e""nv"; cat $f), base64 로 감춘 경로, 디렉터리 통째 검색(grep -r 등)은 못 잡는다.
"""
import fnmatch, glob, json, os, re, subprocess, sys


def load_config(project_dir):
    cfg = os.path.join(project_dir, ".harness", "harness.config")
    if not os.path.isfile(cfg):
        return "", "0"
    try:
        out = subprocess.run(
            ["bash", "-c", '. "$1" >/dev/null 2>&1; printf "%s\\n%s" "${DENY_PATHS:-}" "${DENY_BASH:-0}"', "_", cfg],
            capture_output=True, text=True, timeout=5).stdout
    except Exception:
        return "", "0"
    paths, _, flag = out.rpartition("\n")
    return paths, flag.strip()


def norm_pattern(p):
    """권한 규칙 문법 → (이름 패턴, 경로 패턴). 이름 패턴은 basename 과, 경로 패턴은 전체 경로와 맞춘다."""
    q = p
    while q.startswith(("./", "**/")):
        q = q[2:] if q.startswith("./") else q[3:]
    q = os.path.expanduser(q)
    if "/" not in q.rstrip("/"):
        return q, None
    q = q.replace("**", "*")
    return None, q if q.startswith(("*", "/")) else "*/" + q


SPLIT = re.compile(r"[\s;|&<>()`]+")


def tokens(cmd):
    for raw in SPLIT.split(cmd):
        t = raw.strip("'\"")
        if "=" in t and not t.startswith(("/", ".", "~")):   # VAR=값, --opt=값 → 값만
            t = t.split("=", 1)[1].strip("'\"")
        if t and not t.startswith("-"):
            yield os.path.expanduser(os.path.expandvars(t))


def cd_dirs(cmd, cwd):
    """명령 안의 cd 대상 폴더(있는 것만). cd app && cat .env 같은 경우를 위해."""
    out, words = [], [w.strip("'\"") for w in SPLIT.split(cmd) if w]
    for a, b in zip(words, words[1:]):
        if a == "cd" and not b.startswith("-"):
            d = os.path.expanduser(os.path.expandvars(b))
            d = d if os.path.isabs(d) else os.path.join(cwd, d)
            if os.path.isdir(d):
                out.append(os.path.normpath(d))
    return out


def hits(tok, pats, bases):
    cands = set()
    for b in bases:                                       # 실제로 있는 것만 후보로 둔다
        full = tok if os.path.isabs(tok) else os.path.normpath(os.path.join(b, tok))
        if any(c in tok for c in "*?["):                   # 글로브는 실제로 펼쳐서 본다
            cands |= set(glob.glob(full, include_hidden=True) if sys.version_info >= (3, 11) else glob.glob(full))
        elif os.path.lexists(full):
            cands.add(full)
        if os.path.isabs(tok):
            break
    for full in cands:
        c = full
        name = os.path.basename(c.rstrip("/"))
        for raw, (npat, ppat) in pats:
            if npat is not None and (fnmatch.fnmatchcase(name, npat)):
                return c, raw
            if ppat is not None and (fnmatch.fnmatchcase(full, ppat) or fnmatch.fnmatchcase(full, ppat.rstrip("/*") )):
                return c, raw
    return None


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        return 0
    if data.get("tool_name") != "Bash":
        return 0
    cmd = (data.get("tool_input") or {}).get("command") or ""
    project = os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or os.getcwd()
    paths, flag = load_config(project)
    if flag != "1" or not paths.strip():
        return 0
    pats = [(p, norm_pattern(p)) for p in paths.split()]
    cwd = data.get("cwd") or project
    bases = list(dict.fromkeys([cwd, project] + cd_dirs(cmd, cwd)))
    for t in tokens(cmd):
        h = hits(t, pats, bases)
        if h:
            print(f"secret-guard: 비밀 경로로 보이는 '{h[0]}' 를 건드리는 명령이라 막았다(DENY_PATHS 의 {h[1]}). "
                  "값이 필요하면 사람에게 요청한다. .env.example 같은 예시 파일은 읽어도 된다.", file=sys.stderr)
            return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
