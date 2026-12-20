#!/usr/bin/env bash
# Find files related to a feature keyword: matching paths, matching content, tests, migrations, routes.
set -euo pipefail
if [ $# -lt 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
  echo "Usage: map-touchpoints.sh <keyword> [dir]"
  echo "Lists files whose path or content mentions <keyword> (case-insensitive), grouped by role."
  echo "Skips node_modules, vendor, dist, build, .git. Read-only."
  [ $# -lt 1 ] && exit 2 || exit 0
fi
kw="$1"
dir="${2:-.}"
cd "$dir"
excl='/(node_modules|vendor|dist|build|\.git|\.next|target|__pycache__|\.venv)/'
list_files() {
  if git rev-parse --git-dir >/dev/null 2>&1; then git ls-files; else find . -type f | sed 's|^\./||'; fi
}
files=$(list_files | grep -vE "$excl" || true)

echo "== path matches"
echo "$files" | grep -i -- "$kw" | head -40 || true

echo "== content matches (file: count)"
echo "$files" | while IFS= read -r f; do
  [ -f "$f" ] || continue
  c=$(grep -I -i -c -- "$kw" "$f" 2>/dev/null || true)
  [ "${c:-0}" -gt 0 ] && echo "$c $f"
done | sort -rn | head -30 | awk '{print $2 ": " $1}'

echo "== by role among content matches"
matches=$(echo "$files" | while IFS= read -r f; do [ -f "$f" ] && grep -I -i -q -- "$kw" "$f" 2>/dev/null && echo "$f"; done || true)
echo "tests:";      echo "$matches" | grep -iE '(test|spec)\.|/tests?/|__tests__' | head -10 || true
echo "migrations:"; echo "$matches" | grep -iE 'migration|/migrate' | head -10 || true
echo "routes/api:"; echo "$matches" | grep -iE 'route|controller|/api/|handler|endpoint' | head -10 || true
echo "ui:";         echo "$matches" | grep -iE '\.(tsx|jsx|vue|svelte|blade\.php|html)$' | head -10 || true
echo "config:";     echo "$matches" | grep -iE 'config|\.env|\.ya?ml$|\.toml$' | head -10 || true
exit 0
