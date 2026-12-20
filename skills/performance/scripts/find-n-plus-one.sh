#!/usr/bin/env bash
# Heuristic finder for N+1 and I/O-in-loop candidates. Candidates need confirming with query logs.
set -euo pipefail
usage() { cat <<'U'
Usage: find-n-plus-one.sh [path ...]
Reports query/HTTP/file calls that appear within 6 lines after a loop opener
(for, foreach, while, .map, .forEach, each, range) and common ORM lazy-load hints.
Candidates only: confirm by counting queries for one request (query log, debugbar, EXPLAIN).
Read-only; python3 stdlib.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
python3 -I - "${@:-.}" <<'PY'
import os, re, sys
LOOP = re.compile(r"\b(for|foreach|while)\b.*[({:]|\.(map|forEach|each|flatMap)\(|\bfor\s+\w+\s+in\b|\bfor\s+_?,?\s*\w*\s*:?=\s*range")
IO = re.compile(r"(\.(find|findOne|findMany|findUnique|findById|get|first|where|count|save|create|update|delete|query|execute|fetch|fetchone|fetchall)\s*\(|"
                r"\b(SELECT|INSERT|UPDATE|DELETE)\b|await\s+fetch\(|axios\.|requests\.(get|post)|http\.Get|file_get_contents|"
                r"readFile|->(find|first|get|where|count|save|update|delete)\(|\.objects\.|Model::(find|where))")
SKIP = {"node_modules", "vendor", ".git", "dist", "build", ".venv", "venv", "target", ".next", "__pycache__"}
EXT = {".js", ".ts", ".jsx", ".tsx", ".php", ".py", ".go", ".rb", ".java", ".cs", ".rs", ".vue", ".svelte"}
hits = 0
for base in sys.argv[1:]:
    walk = [(os.path.dirname(base) or ".", [], [os.path.basename(base)])] if os.path.isfile(base) else os.walk(base)
    for root, dirs, files in walk:
        dirs[:] = [d for d in dirs if d not in SKIP]
        for f in files:
            if os.path.splitext(f)[1] not in EXT:
                continue
            p = os.path.join(root, f)
            try:
                lines = open(p, encoding="utf-8", errors="ignore").read().splitlines()
            except OSError:
                continue
            for i, ln in enumerate(lines):
                if LOOP.search(ln):
                    for j in range(i + 1, min(i + 7, len(lines))):
                        if IO.search(lines[j]):
                            print(f"{p}:{j+1}: I/O inside loop opened at line {i+1}: {lines[j].strip()[:110]}")
                            hits += 1
                            break
print(f"-- {hits} candidate(s)")
PY
