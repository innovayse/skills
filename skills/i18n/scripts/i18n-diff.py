#!/usr/bin/env python3
"""Compare JSON locale files for key parity, placeholder parity and empty values. Read-only."""
import argparse
import json
import os
import re
import sys

PH = re.compile(r"\{\{?\s*[\w.]+\s*(?:,[^}]*)?\}\}?|%\{[\w.]+\}|:\w+|%[sd]|\$\{[\w.]+\}")


def flatten(obj, prefix=""):
    out = {}
    if isinstance(obj, dict):
        for k, v in obj.items():
            out.update(flatten(v, f"{prefix}.{k}" if prefix else k))
    else:
        out[prefix] = obj
    return out


def load(path):
    with open(path, encoding="utf-8") as f:
        return flatten(json.load(f))


def placeholders(v):
    return sorted(m.group(0) for m in PH.finditer(v)) if isinstance(v, str) else []


def main():
    ap = argparse.ArgumentParser(
        description="Compare JSON locale files against a default locale file. "
        "Reports missing keys, extra keys, empty values, values identical to default, and placeholder mismatches.")
    ap.add_argument("default", help="path to the default locale JSON, e.g. locales/en.json")
    ap.add_argument("others", nargs="*", help="other locale JSON files; default: all *.json beside the default file")
    args = ap.parse_args()

    try:
        base = load(args.default)
    except Exception as e:
        sys.exit(f"error: cannot parse {args.default}: {e}")
    others = args.others
    if not others:
        d = os.path.dirname(os.path.abspath(args.default))
        others = [os.path.join(d, f) for f in sorted(os.listdir(d))
                  if f.endswith(".json") and os.path.join(d, f) != os.path.abspath(args.default)]
    if not others:
        sys.exit("no other locale files found")

    bad = 0
    print(f"default: {args.default} ({len(base)} keys)")
    for path in others:
        try:
            cur = load(path)
        except Exception as e:
            print(f"[{path}] PARSE ERROR: {e}")
            bad += 1
            continue
        missing = sorted(set(base) - set(cur))
        extra = sorted(set(cur) - set(base))
        empty = sorted(k for k in cur if cur[k] in ("", None))
        same = sorted(k for k in cur if k in base and cur[k] == base[k] and isinstance(cur[k], str) and len(cur[k]) > 3)
        ph = sorted(k for k in cur if k in base and placeholders(base[k]) != placeholders(cur[k]))
        print(f"[{path}] keys={len(cur)} missing={len(missing)} extra={len(extra)} empty={len(empty)} "
              f"same_as_default={len(same)} placeholder_mismatch={len(ph)}")
        for label, items in (("MISSING", missing), ("EXTRA", extra), ("EMPTY", empty), ("PLACEHOLDER", ph)):
            for k in items[:30]:
                print(f"  {label}: {k}")
            if len(items) > 30:
                print(f"  {label}: ... {len(items) - 30} more")
        for k in same[:15]:
            print(f"  SAME_AS_DEFAULT (untranslated?): {k}")
        if missing or extra or empty or ph:
            bad += 1
    print("RESULT: " + ("FAIL" if bad else "PASS"))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
