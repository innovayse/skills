#!/usr/bin/env bash
# Find every reference to a symbol: code (word match), plus text/string/config mentions.
set -euo pipefail
usage() { cat <<'U'
Usage: find-usages.sh <symbol> [path ...]
Prints, per file, the count of word-boundary matches, then each match line,
then case-insensitive and kebab/snake/camel variants (strings, routes, configs, templates).
Use before rename/move/delete. Zero code matches plus zero text matches = candidate for removal.
Read-only.
U
}
case "${1:-}" in -h|--help|"") usage; [ -z "${1:-}" ] && exit 2; exit 0;; esac
sym=$1; shift
paths=("${@:-.}")
EXC=(--exclude-dir=node_modules --exclude-dir=vendor --exclude-dir=.git --exclude-dir=dist --exclude-dir=build --exclude-dir=.venv --exclude-dir=target --exclude-dir=.next --exclude=*.min.js --exclude=*.map)
echo "== Word matches for '$sym' (per file)"
grep -rIwc "${EXC[@]}" -e "$sym" "${paths[@]}" 2>/dev/null | grep -v ':0$' | sort -t: -k2 -nr || echo "(none)"
echo "== Lines"
grep -rIwn "${EXC[@]}" -e "$sym" "${paths[@]}" 2>/dev/null | cut -c1-200 | head -100 || true
# variants: camelCase -> snake_case and kebab-case
snake=$(printf '%s' "$sym" | sed -E 's/([a-z0-9])([A-Z])/\1_\2/g' | tr '[:upper:]' '[:lower:]')
kebab=$(printf '%s' "$snake" | tr '_' '-')
for v in "$snake" "$kebab"; do
  [ "$v" = "$sym" ] && continue
  echo "== Variant '$v'"
  grep -rIn "${EXC[@]}" -e "$v" "${paths[@]}" 2>/dev/null | cut -c1-200 | head -30 || true
done
echo "== Substring/case-insensitive matches not already word matches (strings, reflection, config)"
grep -rIin "${EXC[@]}" -e "$sym" "${paths[@]}" 2>/dev/null | grep -vwi -e "$sym" | cut -c1-200 | head -30 || true
exit 0
