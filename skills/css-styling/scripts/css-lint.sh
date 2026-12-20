#!/usr/bin/env bash
# Heuristic scan of style files and templates for common CSS problems. Read-only.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  cat <<'USAGE'
Usage: css-lint.sh [path ...]
Scans CSS/SCSS/Vue/TSX/JSX/Svelte/HTML files (default: current directory) and prints
file:line hits for: !important, hardcoded hex colors, outline removal, 100vh,
z-index >= 100, fixed px widths >= 300, desktop-first max-width queries,
overflow hidden, inline style attributes.
Heuristic only: every hit needs a human decision. Exit code is always 0.
USAGE
  exit 0
fi
paths=("$@")
[ ${#paths[@]} -eq 0 ] && paths=(.)
inc=(--include=*.css --include=*.scss --include=*.sass --include=*.less --include=*.vue
     --include=*.tsx --include=*.jsx --include=*.svelte --include=*.html --include=*.astro)
exc=(--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=build
     --exclude-dir=.nuxt --exclude-dir=.next --exclude-dir=.output --exclude-dir=vendor)
scan() {
  local label="$1" pattern="$2"
  local out
  out=$(grep -rnE "${inc[@]}" "${exc[@]}" -e "$pattern" "${paths[@]}" 2>/dev/null | head -50 || true)
  local n
  n=$(printf '%s' "$out" | grep -c . || true)
  echo "== $label ($n shown, max 50)"
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}
scan "important"            '!important'
scan "hex-colors"           '#[0-9a-fA-F]{3,8}\b[^"]*;|:[[:space:]]*#[0-9a-fA-F]{3,8}'
scan "outline-removed"      'outline:[[:space:]]*(none|0)\b|focus:outline-none'
scan "100vh"                '(^|[^a-z-])100vh|h-screen'
scan "high-z-index"         'z-index:[[:space:]]*[0-9]{3,}|z-\[[0-9]{3,}\]'
scan "fixed-wide-px"        '(^|[^-a-z])width:[[:space:]]*[3-9][0-9]{2,}px|w-\[[3-9][0-9]{2,}px\]'
scan "desktop-first-media"  '@media[^{]*max-width'
scan "overflow-hidden"      'overflow(-x)?:[[:space:]]*hidden|overflow-(x-)?hidden'
scan "inline-style"         'style="[^"]*"|style=\{\{'
exit 0
