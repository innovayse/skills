#!/usr/bin/env bash
# List likely hardcoded user-facing strings in templates. Read-only, heuristic.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  cat <<'USAGE'
Usage: find-hardcoded.sh [path ...]
Scans .vue/.tsx/.jsx/.svelte/.html/.blade.php/.astro files (default: current directory) for:
text between tags that contains letters, and literal placeholder=, title=, alt=, aria-label=
attributes that are not bound to an expression or translation call.
Heuristic: expect false positives (class names, code). Review each hit. Exit code is always 0.
USAGE
  exit 0
fi
paths=("$@")
[ ${#paths[@]} -eq 0 ] && paths=(.)
inc=(--include=*.vue --include=*.tsx --include=*.jsx --include=*.svelte --include=*.html
     --include=*.astro --include=*.php)
exc=(--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=build
     --exclude-dir=.nuxt --exclude-dir=.next --exclude-dir=.output --exclude-dir=vendor)
echo "== text between tags"
grep -rnE "${inc[@]}" "${exc[@]}" -e '>[[:space:]]*[A-Za-z][A-Za-z ,.!?'"'"'-]{2,}[[:space:]]*<' "${paths[@]}" 2>/dev/null \
  | grep -vE '\{\{|\$t\(|\bt\(|__\(|@lang|trans\(|<script|<style|//|<!--' | head -60 || true
echo "== literal attributes"
grep -rnE "${inc[@]}" "${exc[@]}" -e '(^|[[:space:]])(placeholder|title|alt|aria-label)="[A-Za-z][^"]*"' "${paths[@]}" 2>/dev/null \
  | grep -vE '\$t\(|\bt\(|__\(|@lang' | head -60 || true
exit 0
