#!/usr/bin/env bash
# Scan files for error-handling smells: empty catch, swallowed exceptions, ignored errors, unawaited promises.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  cat <<U
Usage: find-error-smells.sh [path ...]
Paths default to files changed vs HEAD (git diff --name-only) when in a git repo, else '.'.
Prints SMELL<TAB>file:line<TAB>text. Exit 0 when nothing found, 1 when smells found.
Heuristic and read-only; review each hit by hand.
U
  exit 0
fi
targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    while IFS= read -r f; do [ -f "$f" ] && targets+=("$f"); done < <(git diff --name-only HEAD 2>/dev/null)
  fi
  [ ${#targets[@]} -eq 0 ] && targets=(.)
fi
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
g() { # label regex
  grep -rnE --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor --exclude-dir=dist --exclude-dir=build --exclude-dir=__pycache__ --exclude-dir=.venv \
    --include='*.js' --include='*.ts' --include='*.tsx' --include='*.jsx' --include='*.mjs' --include='*.py' --include='*.php' --include='*.go' --include='*.rs' --include='*.java' --include='*.kt' --include='*.cs' --include='*.rb' \
    -e "$2" "${targets[@]}" 2>/dev/null | sed "s/^/$1	/" >> "$tmp" || true
}
g EMPTY-CATCH     'catch *(\([^)]*\))? *\{ *\}'
g EMPTY-CATCH     '\.catch\(\s*\(\)\s*=>\s*(\{\s*\})?\s*\)'
g BARE-EXCEPT     'except *:\s*(pass)?\s*$'
g EXCEPT-PASS     'except [A-Za-z., ()]+( as [a-z_]+)?:\s*pass\b'
g PHP-SILENCE     '@\$?[a-zA-Z_]+\(|catch *\(\\?(Throwable|Exception) *\$[a-z]+\) *\{ *\}'
g GO-IGNORED-ERR  '_ *:?= *[A-Za-z_.]+\(.*\)\s*$|, *_ *:?= .*\(.*\)'
g RUST-UNWRAP     '\.unwrap\(\)|\.expect\("'
g PANIC           '\bpanic\('
g RUBY-RESCUE-ALL 'rescue *(Exception)?\s*$'
g PROCESS-EXIT    'process\.exit\(0\)'
g LOG-AND-RETHROW 'console\.(error|log)\(.*\);?\s*throw'
sort -u "$tmp"
[ -s "$tmp" ] && exit 1 || { echo "no smells found"; exit 0; }
