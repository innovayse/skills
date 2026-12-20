#!/usr/bin/env bash
# Heuristic grep scan for common accessibility defects in templates and styles. Read-only.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  cat <<'USAGE'
Usage: a11y-scan.sh [path ...]
Scans HTML/Vue/JSX/TSX/Svelte/Blade/CSS files (default: current directory) and prints
file:line hits for: img without alt, clickable div/span, positive tabindex, outline removal,
placeholder-only inputs, target=_blank without rel, autoplay media, viewport zoom lock,
html without lang, anchors without href, icon-only buttons (heuristic), role=button on button.
Heuristic only: confirm each hit by reading the file. Exit code is always 0.
USAGE
  exit 0
fi
paths=("$@")
[ ${#paths[@]} -eq 0 ] && paths=(.)
inc=(--include=*.html --include=*.vue --include=*.tsx --include=*.jsx --include=*.svelte
     --include=*.astro --include=*.php --include=*.css --include=*.scss)
exc=(--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=build
     --exclude-dir=.nuxt --exclude-dir=.next --exclude-dir=.output --exclude-dir=vendor)
scan() {
  local label="$1" pattern="$2" out n
  out=$(grep -rnE "${inc[@]}" "${exc[@]}" -e "$pattern" "${paths[@]}" 2>/dev/null | head -40 || true)
  n=$(printf '%s' "$out" | grep -c . || true)
  echo "== $label ($n shown, max 40)"
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}
scan "img-without-alt (1.1.1)"          '<img\b[^>]*>' | awk '/^==/ {print; next} !/ alt=| :alt=|\{\.\.\./ {print}'
scan "clickable-div-span (2.1.1)"        '<(div|span|li|td)\b[^>]*(@click|v-on:click|onClick)'
scan "positive-tabindex (2.4.3)"         'tabindex=["{]?[1-9]'
scan "outline-removed (2.4.7)"           'outline:[[:space:]]*(none|0)\b|focus:outline-none'
scan "placeholder-only-input (3.3.2)"    '<input\b[^>]*placeholder='
scan "target-blank-no-rel"               'target=["'\'']_blank["'\''][^>]*>' | awk '/^==/ {print; next} !/rel=/ {print}'
scan "autoplay-media (1.4.2)"            '<(video|audio)\b[^>]*autoplay'
scan "zoom-disabled (1.4.4)"             'user-scalable=no|maximum-scale=1(\.0)?[^0-9]'
scan "html-without-lang (3.1.1)"         '<html\b'  | awk '/^==/ {print; next} !/lang=/ {print}'
scan "anchor-without-href (2.1.1)"       '<a\b[^>]*>' | awk '/^==/ {print; next} !/href=|:href|to=|:to|v-bind:href/ {print}'
scan "redundant-role-button (4.1.2)"     '<button\b[^>]*role=["'\'']button'
scan "icon-only-button-candidate (4.1.2)" '<button\b[^>]*>[[:space:]]*<(svg|i|Icon|img)\b'
exit 0
