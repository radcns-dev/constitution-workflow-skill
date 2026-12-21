#!/usr/bin/env python3
"""merge-rules.py <플러그인 정본> <프로젝트 RULES.md> <예전 줄 해시 목록> <출력> — RULES.md 갱신본을 만든다(0.6.2).

정본(표시 줄까지)에 프로젝트 RULES.md 의 프로젝트 규칙을 붙여 <출력> 에 쓴다. 프로젝트 파일이 없으면 정본을 그대로 쓴다.
- 프로젝트 파일에 표시 줄(harness:project-rules)이 있으면 그 아래를 그대로 옮긴다.
- 표시 줄이 없는 예전 파일(0.6.1 이하)은 예전 플러그인 정본에 없던 줄만 골라 표시 줄 아래로 옮기고 확인 주석을 단다.
  예전 정본 줄은 <예전 줄 해시 목록>(줄 내용의 sha1 앞 16자)으로 가린다. 정본 줄을 고쳐 쓴 경우도 그 줄이 옮겨지므로 잃는 줄은 없다.
표준 출력: 옮긴 프로젝트 줄 수.
"""
import hashlib, os, sys

MARK = "<!-- harness:project-rules"


def h(line):
    return hashlib.sha1(line.rstrip().encode("utf-8")).hexdigest()[:16]


def main(src, dst, known_path, out):
    canon = open(src, encoding="utf-8").read().splitlines()
    i = next((n for n, l in enumerate(canon) if l.startswith(MARK)), None)
    head = canon if i is None else canon[: i + 1]
    keep = []
    if os.path.isfile(dst):
        old = open(dst, encoding="utf-8").read().splitlines()
        j = next((n for n, l in enumerate(old) if l.startswith(MARK)), None)
        if j is not None:
            keep = old[j + 1:]
        else:
            known = {l.strip() for l in open(known_path, encoding="utf-8") if l.strip() and not l.startswith("#")}
            known |= {h(l) for l in canon}
            extra = [l for l in old if l.strip() and h(l) not in known]
            if extra:
                keep = ["", "<!-- 예전 RULES.md 에서 플러그인 정본에 없던 줄을 자동으로 옮겼다. 확인한 뒤 이 주석을 지운다 -->"] + extra
    while keep and not keep[-1].strip():
        keep.pop()
    text = "\n".join(head + keep) + "\n"
    with open(out, "w", encoding="utf-8") as f:
        f.write(text)
    print(sum(1 for l in keep if l.strip() and not l.startswith("<!--")))


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(*sys.argv[1:])
