#!/usr/bin/env python3
"""Audit environment variable usage (read-only).

Reports: env keys read in source, keys in .env.example, differences,
real env files that are tracked by git, and missing .gitignore rules.
Never prints values from env files.
"""
import os, re, subprocess, sys

USAGE = """Usage: env-audit.py [project_dir]
Scans source for env reads, compares with .env.example, checks .gitignore
and tracked env files. Read-only. Exit code 1 if problems are found."""

SKIP = {"node_modules", "vendor", ".git", "dist", "build", ".next", ".nuxt",
        "__pycache__", ".venv", "venv", "target", "coverage"}
EXTS = {".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".vue", ".svelte", ".py",
        ".php", ".go", ".rs", ".rb", ".cs", ".java", ".kt"}
PATTERNS = [
    r"process\.env\.([A-Z][A-Z0-9_]*)",
    r"process\.env\[['\"]([A-Z][A-Z0-9_]*)['\"]\]",
    r"import\.meta\.env\.([A-Z][A-Z0-9_]*)",
    r"os\.environ\[['\"]([A-Z][A-Z0-9_]*)['\"]\]",
    r"os\.environ\.get\(['\"]([A-Z][A-Z0-9_]*)['\"]",
    r"os\.getenv\(['\"]([A-Z][A-Z0-9_]*)['\"]",
    r"os\.Getenv\(\"([A-Z][A-Z0-9_]*)\"\)",
    r"\bgetenv\(['\"]([A-Z][A-Z0-9_]*)['\"]",
    r"\benv\(['\"]([A-Z][A-Z0-9_]*)['\"]",
    r"\$_(?:ENV|SERVER)\[['\"]([A-Z][A-Z0-9_]*)['\"]\]",
    r"env::var\(\"([A-Z][A-Z0-9_]*)\"\)",
    r"ENV\[['\"]([A-Z][A-Z0-9_]*)['\"]\]",
]
RX = [re.compile(p) for p in PATTERNS]
IGNORE_NEEDED = [".env", ".env.local"]


def git(args, cwd):
    try:
        r = subprocess.run(["git"] + args, cwd=cwd, capture_output=True, text=True)
        return r.stdout.splitlines() if r.returncode == 0 else None
    except OSError:
        return None


def scan(root):
    found = {}
    for d, dirs, files in os.walk(root):
        dirs[:] = [x for x in dirs if x not in SKIP]
        for f in files:
            if os.path.splitext(f)[1] not in EXTS:
                continue
            p = os.path.join(d, f)
            try:
                text = open(p, encoding="utf-8", errors="ignore").read()
            except OSError:
                continue
            for rx in RX:
                for m in rx.finditer(text):
                    found.setdefault(m.group(1), set()).add(os.path.relpath(p, root))
    return found


def example_keys(root):
    keys = set()
    p = os.path.join(root, ".env.example")
    if not os.path.isfile(p):
        return None
    for line in open(p, encoding="utf-8", errors="ignore"):
        m = re.match(r"\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=", line)
        if m:
            keys.add(m.group(1))
    return keys


def main():
    if len(sys.argv) > 1 and sys.argv[1] in ("-h", "--help"):
        print(USAGE)
        return 0
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
    problems = 0
    used = scan(root)
    ex = example_keys(root)
    print(f"Project: {root}")
    print(f"Keys read in source: {len(used)}")
    files_per_key = {k: v for k, v in used.items()}
    multi = set()
    for v in files_per_key.values():
        multi |= v
    print(f"Files reading env directly: {len(multi)}")
    if len(multi) > 1:
        print("  WARN: more than one file reads the environment; centralize in one config module")
        for f in sorted(multi)[:15]:
            print(f"   - {f}")
        problems += 1
    if ex is None:
        print(".env.example: MISSING")
        problems += 1
    else:
        miss = sorted(set(used) - ex)
        extra = sorted(ex - set(used))
        print(f".env.example: {len(ex)} keys")
        if miss:
            problems += 1
            print("  Read in code but not in .env.example:")
            for k in miss:
                print(f"   - {k}  ({', '.join(sorted(used[k])[:2])})")
        if extra:
            print("  In .env.example but not read in code (check config module/framework):")
            for k in extra:
                print(f"   - {k}")
    gi = os.path.join(root, ".gitignore")
    rules = open(gi).read().splitlines() if os.path.isfile(gi) else []
    stripped = {r.strip() for r in rules}
    for need in IGNORE_NEEDED:
        if need not in stripped and not any(r in stripped for r in (".env*", ".env.*")):
            print(f".gitignore: missing rule '{need}'")
            problems += 1
    tracked = git(["ls-files"], root)
    if tracked is not None:
        bad = [t for t in tracked
               if re.search(r"(^|/)\.env(\.|$)", t)
               and not t.endswith((".example", ".sample", ".template", ".dist"))]
        if bad:
            problems += 1
            print("Tracked env files (rotate secrets inside them):")
            for b in bad:
                print(f"   - {b}")
    else:
        print("git: not a repository or git unavailable; tracked-file check skipped")
    pub = [k for k in used if re.match(r"(VITE|NEXT_PUBLIC|NUXT_PUBLIC|REACT_APP|PUBLIC)_", k)
           and re.search(r"SECRET|PRIVATE|PASSWORD|TOKEN", k)]
    for k in pub:
        problems += 1
        print(f"WARN: public-prefixed key looks secret: {k}")
    print("Result:", "PROBLEMS FOUND" if problems else "OK")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
