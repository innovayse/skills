#!/usr/bin/env python3
"""Scan files or a git diff for likely committed secrets. Prints location and masked value only."""
import argparse, os, re, subprocess, sys

PATTERNS = [
    ("AWS access key id", re.compile(r"\b(AKIA|ASIA)[0-9A-Z]{16}\b")),
    ("Private key block", re.compile(r"-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY")),
    ("GitHub token", re.compile(r"\bgh[pousr]_[A-Za-z0-9]{30,}\b")),
    ("Slack token", re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}\b")),
    ("Stripe live key", re.compile(r"\b[sr]k_live_[A-Za-z0-9]{16,}\b")),
    ("Google API key", re.compile(r"\bAIza[0-9A-Za-z_\-]{35}\b")),
    ("JWT", re.compile(r"\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b")),
    ("URL with credentials", re.compile(r"\b[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s:@]{3,}@[^/\s]+")),
    ("Generic assignment", re.compile(
        r"(?i)\b[\w.-]*(api[_-]?key|secret|token|passwd|password|private[_-]?key)[\w.-]*\s*[:=]\s*['\"]([^'\"\s]{8,})['\"]")),
]
PLACEHOLDER = re.compile(r"(?i)(example|changeme|your[_-]|xxx|<.*>|\$\{|%s|dummy|placeholder|test|sample|\*{3,}|process\.env|getenv)")
SKIP_DIRS = {".git", "node_modules", "vendor", "dist", "build", ".venv", "venv", "__pycache__", ".next", "target"}
SKIP_EXT = {".png", ".jpg", ".jpeg", ".gif", ".ico", ".pdf", ".zip", ".gz", ".woff", ".woff2", ".lock", ".map", ".min.js"}


def mask(v):
    return "*" * max(len(v) - 4, 4) + v[-4:]


def scan_line(path, no, line, out):
    for name, rx in PATTERNS:
        m = rx.search(line)
        if not m:
            continue
        val = m.group(m.lastindex) if name == "Generic assignment" else m.group(0)
        if PLACEHOLDER.search(val):
            continue
        out.append((path, no, name, mask(val)))


def files_under(paths):
    for p in paths:
        if os.path.isfile(p):
            yield p
            continue
        for root, dirs, files in os.walk(p):
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
            for f in files:
                if os.path.splitext(f)[1].lower() not in SKIP_EXT:
                    yield os.path.join(root, f)


def main():
    ap = argparse.ArgumentParser(description=__doc__, epilog="Exit code 1 if findings exist, 0 if none.")
    ap.add_argument("paths", nargs="*", default=["."], help="files or dirs to scan (default: .)")
    ap.add_argument("--diff", metavar="RANGE", nargs="?", const="WORKTREE",
                    help="scan added lines of a git diff instead (RANGE like origin/main...HEAD; no value = working tree + staged)")
    a = ap.parse_args()
    out = []
    if a.diff:
        cmds = [["git", "diff", "-U0"], ["git", "diff", "--cached", "-U0"]] if a.diff == "WORKTREE" else [["git", "diff", "-U0", a.diff]]
        for c in cmds:
            r = subprocess.run(c, capture_output=True, text=True)
            if r.returncode != 0:
                sys.exit("git diff failed: " + r.stderr.strip())
            path, no = "?", 0
            for line in r.stdout.splitlines():
                if line.startswith("+++ b/"):
                    path = line[6:]
                elif line.startswith("@@"):
                    m = re.search(r"\+(\d+)", line)
                    no = int(m.group(1)) - 1 if m else 0
                elif line.startswith("+") and not line.startswith("+++"):
                    no += 1
                    scan_line(path, no, line[1:], out)
    else:
        for f in files_under(a.paths):
            try:
                with open(f, "r", encoding="utf-8", errors="ignore") as fh:
                    for i, line in enumerate(fh, 1):
                        if len(line) < 2000:
                            scan_line(f, i, line, out)
            except OSError:
                pass
        r = subprocess.run(["git", "ls-files", "--", ".env", ".env.*", "*.pem", "*.key", "id_rsa*"],
                           capture_output=True, text=True)
        for t in r.stdout.split():
            if not t.endswith((".example", ".sample", ".template")):
                out.append((t, 0, "Sensitive file tracked by git", "(file)"))
    for path, no, name, val in out:
        print(f"{path}:{no}: {name}: {val}")
    print(f"-- {len(out)} candidate(s). Verify each; rotate real secrets; values are masked.")
    sys.exit(1 if out else 0)


if __name__ == "__main__":
    main()
