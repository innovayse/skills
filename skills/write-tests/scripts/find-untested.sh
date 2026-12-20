#!/usr/bin/env bash
# List source files that have no sibling/mirrored test file by name. Name-based heuristic only.
set -euo pipefail
usage() { cat <<'U'
Usage: find-untested.sh [src-dir]
Lists source files under src-dir (default: src, else app, lib, pkg, cmd, .) whose base name does not
appear in any test file name. Verify with coverage before concluding a file is untested.
Read-only.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
src="${1:-}"
if [ -z "$src" ]; then for d in src app lib pkg cmd .; do [ -d "$d" ] && { src=$d; break; }; done; fi
SKIP='node_modules|vendor|\.git|dist|build|\.venv|venv|target|\.next|__pycache__|migrations?'
tests=$(find . -type f \( -name '*.test.*' -o -name '*.spec.*' -o -name 'test_*' -o -name '*_test.*' -o -name '*Test.*' -o -name '*Tests.*' \) 2>/dev/null | grep -Ev "/($SKIP)/" || true)
tnames=$(printf '%s\n' "$tests" | sed 's#.*/##' | sed -E 's/\.(test|spec)\././; s/^test_//; s/_test\././; s/Tests?\././' | sed -E 's/\.[^.]+$//' | tr '[:upper:]' '[:lower:]' | sort -u)
n=0
while IFS= read -r f; do
  b=$(basename "$f"); b=${b%.*}; lb=$(printf '%s' "$b" | tr '[:upper:]' '[:lower:]')
  case "$lb" in index|main|__init__|types|constants|config|setup) continue;; esac
  if ! printf '%s\n' "$tnames" | grep -qx "$lb"; then echo "$f"; n=$((n+1)); fi
done < <(find "$src" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' -o -name '*.py' -o -name '*.go' -o -name '*.php' -o -name '*.rs' -o -name '*.java' -o -name '*.cs' -o -name '*.vue' \) 2>/dev/null \
  | grep -Ev "/($SKIP)/|\.(test|spec|d)\.|_test\.|^./tests?/|/tests?/|/__tests__/|Test\.|Tests\." | sort)
echo "-- $n file(s) without a name-matched test"
exit 0
