#!/usr/bin/env python3
"""Check that file paths mentioned in a plan exist in the repository.

Reads a plan (file or stdin), extracts path-like tokens (backticked or in "files:" lists),
and reports each as OK, NEW (line marked new/create), or MISSING. Read-only.
Exit code 1 when any MISSING path is found.
"""
import argparse
import os
import re
import sys

PATH_RE = re.compile(r"[A-Za-z0-9_.@\-]+(?:/[A-Za-z0-9_.@\-\[\]\(\)]+)+(?:\.[A-Za-z0-9]+)?|[A-Za-z0-9_\-]+\.[A-Za-z]{1,5}")
SKIP_EXT = {"com", "org", "net", "io", "dev", "md5", "e.g", "i.e"}


def main():
    p = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    p.add_argument("plan", nargs="?", help="plan file (default: stdin)")
    p.add_argument("--root", default=".", help="repository root (default: .)")
    a = p.parse_args()
    text = open(a.plan, encoding="utf-8").read() if a.plan else sys.stdin.read()
    missing = 0
    seen = set()
    for line in text.splitlines():
        tokens = re.findall(r"`([^`]+)`", line)
        if re.search(r"files?:", line, re.I):
            tokens += re.split(r"[,\s]+", line.split(":", 1)[1])
        for tok in tokens:
            tok = tok.strip().strip(",;.()")
            if not tok or tok in seen or " " in tok or "<" in tok or "*" in tok:
                continue
            if not PATH_RE.fullmatch(tok) or "/" not in tok and "." not in tok:
                continue
            if tok.startswith("http") or tok.rsplit(".", 1)[-1].lower() in SKIP_EXT:
                continue
            seen.add(tok)
            after = line[line.find(tok) + len(tok):][:12]
            is_new = bool(re.search(r"\b(new|create[sd]?)\b", after, re.I))
            if os.path.exists(os.path.join(a.root, tok)):
                print("OK       %s" % tok)
            elif is_new:
                print("NEW      %s" % tok)
            else:
                print("MISSING  %s" % tok)
                missing += 1
    print("-- %d checked, %d missing" % (len(seen), missing))
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
