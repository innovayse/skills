#!/usr/bin/env python3
"""Find every version holder in a repository and check that they agree.

Read-only. Looks at package.json, composer.json, pyproject.toml, Cargo.toml,
setup.py, setup.cfg, *.csproj, VERSION, and `__version__` assignments.
"""
import argparse
import json
import os
import re
import subprocess
import sys

SKIP_DIRS = {".git", "node_modules", "vendor", "dist", "build", "target", "__pycache__", ".venv", "venv", ".next"}


def tracked_files(root):
    try:
        out = subprocess.run(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard"], cwd=root, capture_output=True, text=True, check=True
        ).stdout.splitlines()
        return out
    except (subprocess.CalledProcessError, FileNotFoundError):
        found = []
        for d, dirs, files in os.walk(root):
            dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
            for f in files:
                found.append(os.path.relpath(os.path.join(d, f), root))
        return found


def read(root, rel):
    try:
        with open(os.path.join(root, rel), encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError:
        return ""


def find_versions(root):
    results = []
    for rel in tracked_files(root):
        parts = rel.split("/")
        if any(p in SKIP_DIRS for p in parts):
            continue
        base = parts[-1]
        text = None
        if base in ("package.json", "composer.json"):
            text = read(root, rel)
            try:
                v = json.loads(text).get("version")
            except ValueError:
                v = None
            if v:
                results.append((rel, v))
        elif base in ("pyproject.toml", "Cargo.toml"):
            text = read(root, rel)
            m = re.search(r'^\[(?:project|package|tool\.poetry)\][^\[]*?^version\s*=\s*"([^"]+)"', text, re.M | re.S)
            if m:
                results.append((rel, m.group(1)))
        elif base in ("setup.py", "setup.cfg"):
            text = read(root, rel)
            m = re.search(r'version\s*[=:]\s*["\']?([0-9][^"\'\s,]*)', text)
            if m:
                results.append((rel, m.group(1)))
        elif base.endswith(".csproj"):
            text = read(root, rel)
            m = re.search(r"<Version>([^<]+)</Version>", text)
            if m:
                results.append((rel, m.group(1)))
        elif base == "VERSION":
            v = read(root, rel).strip()
            if v:
                results.append((rel, v.splitlines()[0]))
        elif base.endswith(".py") and base in ("__init__.py", "version.py", "_version.py", "__version__.py"):
            text = read(root, rel)
            m = re.search(r'^__version__\s*=\s*["\']([^"\']+)["\']', text, re.M)
            if m:
                results.append((rel, m.group(1)))
    return results


def main():
    ap = argparse.ArgumentParser(
        description="List version holders and check they agree. Read-only.",
        epilog="Exit 0 = all agree (and match --expect if given), 1 = mismatch, 2 = no holders found.",
    )
    ap.add_argument("-r", "--root", default=".", help="repository root (default: current directory)")
    ap.add_argument("-e", "--expect", help="version every holder must equal, e.g. 1.4.0 (leading v ignored)")
    ap.add_argument("-s", "--stale", help="old version to search for in text files (stale reference check)")
    args = ap.parse_args()

    root = os.path.abspath(args.root)
    holders = find_versions(root)
    if not holders:
        print("no version holders found")
        return 2

    width = max(len(r) for r, _ in holders)
    for rel, v in holders:
        print(f"{rel.ljust(width)}  {v}")

    versions = {v.lstrip("v") for _, v in holders}
    status = 0
    if len(versions) > 1:
        print("MISMATCH: holders disagree: " + ", ".join(sorted(versions)))
        status = 1
    if args.expect:
        want = args.expect.lstrip("v")
        wrong = [(r, v) for r, v in holders if v.lstrip("v") != want]
        if wrong:
            print(f"MISMATCH: expected {want}; differing: " + ", ".join(r for r, _ in wrong))
            status = 1
    if args.stale:
        old = args.stale.lstrip("v")
        pat = re.compile(r"(?<![\d.])v?" + re.escape(old) + r"(?![\d.])")
        for rel in tracked_files(root):
            if rel.endswith(("lock", ".lock", ".json")) and "lock" in rel:
                continue
            if any(p in SKIP_DIRS for p in rel.split("/")) or rel.upper().startswith("CHANGELOG"):
                continue
            text = read(root, rel)
            for i, line in enumerate(text.splitlines(), 1):
                if pat.search(line):
                    print(f"STALE? {rel}:{i}: {line.strip()[:100]}")
                    status = max(status, 1)
                    break
    if status == 0:
        print("ok: all version holders agree")
    return status


if __name__ == "__main__":
    sys.exit(main())
