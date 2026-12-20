#!/usr/bin/env python3
"""Lint markdown docs: broken relative links, unlabeled code fences, leftover placeholders, secret-like values.

Read-only. Exit code 1 when any problem is found.
"""
import argparse
import os
import re
import sys

PLACEHOLDER = re.compile(r"\b(TODO|FIXME|XXX|lorem ipsum|TBD)\b|<your-[a-z-]+>|\bchangeme\b", re.I)
SECRET = re.compile(
    r"(AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{30,}|sk-[A-Za-z0-9]{20,}|xox[bap]-[A-Za-z0-9-]{10,}|"
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----|(?:password|secret|token|api[_-]?key)\s*[=:]\s*['\"]?[A-Za-z0-9/+_\-]{16,})",
    re.I,
)
LINK = re.compile(r"(?<!\!)\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)|!\[[^\]]*\]\(([^)\s]+)\)")


def check(path):
    problems = []
    base = os.path.dirname(path)
    in_fence = False
    fence_marker = ""
    with open(path, encoding="utf-8", errors="replace") as fh:
        lines = fh.read().splitlines()
    for n, line in enumerate(lines, 1):
        m = re.match(r"^(\s*)(```+|~~~+)(.*)$", line)
        if m:
            if not in_fence:
                in_fence = True
                fence_marker = m.group(2)[:3]
                if not m.group(3).strip():
                    problems.append((n, "code fence without language tag"))
            elif line.strip().startswith(fence_marker):
                in_fence = False
            continue
        if PLACEHOLDER.search(line):
            problems.append((n, "placeholder text: %s" % line.strip()[:70]))
        if SECRET.search(line):
            problems.append((n, "possible secret value (verify and replace with a dummy)"))
        if in_fence:
            continue
        for lm in LINK.finditer(line):
            target = lm.group(1) or lm.group(2)
            if re.match(r"^(https?:|mailto:|#|tel:)", target):
                continue
            target = target.split("#")[0].split("?")[0]
            if not target:
                continue
            full = os.path.normpath(os.path.join(base, target))
            if not os.path.exists(full):
                problems.append((n, "broken link: %s" % target))
    if in_fence:
        problems.append((len(lines), "unclosed code fence"))
    return problems


def main():
    p = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    p.add_argument("files", nargs="+", help="markdown files or directories to check")
    a = p.parse_args()
    paths = []
    for f in a.files:
        if os.path.isdir(f):
            for dp, dn, fn in os.walk(f):
                dn[:] = [d for d in dn if d not in ("node_modules", "vendor", ".git")]
                paths += [os.path.join(dp, x) for x in fn if x.endswith((".md", ".mdx"))]
        else:
            paths.append(f)
    total = 0
    for path in sorted(paths):
        if not os.path.isfile(path):
            print("%s: file not found" % path)
            total += 1
            continue
        for n, msg in check(path):
            print("%s:%d: %s" % (path, n, msg))
            total += 1
    print("-- %d file(s), %d problem(s)" % (len(paths), total))
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
