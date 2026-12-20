#!/usr/bin/env python3
"""Verify `path:line` references in an explanation against the real files.

Reads text (file or stdin), finds tokens like src/app.ts:42 or src/app.ts:10-20,
and reports whether the file exists and the line numbers are in range. Prints the
referenced line so each claim can be compared by eye. Read-only.
Exit code 1 if any reference is broken.
"""
import argparse
import os
import re
import sys

REF = re.compile(r"([A-Za-z0-9_./@\-\[\]\(\)]+\.[A-Za-z0-9]+):(\d+)(?:-(\d+))?")


def main():
    p = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    p.add_argument("text", nargs="?", help="file containing the explanation (default: stdin)")
    p.add_argument("--root", default=".", help="repository root (default: .)")
    p.add_argument("--quiet", action="store_true", help="do not print the referenced line text")
    a = p.parse_args()
    text = open(a.text, encoding="utf-8").read() if a.text else sys.stdin.read()
    bad = 0
    seen = set()
    for m in REF.finditer(text):
        path, start, end = m.group(1), int(m.group(2)), m.group(3)
        end = int(end) if end else start
        key = (path, start, end)
        if key in seen or path.startswith("http"):
            continue
        seen.add(key)
        full = os.path.join(a.root, path)
        if not os.path.isfile(full):
            print("BROKEN  %s:%d  (file not found)" % (path, start))
            bad += 1
            continue
        with open(full, encoding="utf-8", errors="replace") as fh:
            lines = fh.read().splitlines()
        if start < 1 or end > len(lines) or end < start:
            print("BROKEN  %s:%d-%d  (file has %d lines)" % (path, start, end, len(lines)))
            bad += 1
            continue
        shown = "" if a.quiet else "  | " + lines[start - 1].strip()[:100]
        print("OK      %s:%d%s%s" % (path, start, "-%d" % end if end != start else "", shown))
    print("-- %d references, %d broken" % (len(seen), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
