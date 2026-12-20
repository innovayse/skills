#!/usr/bin/env bash
# Find leftover conflict markers and unmerged paths. Exit 1 if anything is left.
set -euo pipefail

usage() {
  cat <<'U'
Usage: check-markers.sh [PATH ...] [-h]
Searches tracked and untracked (not ignored) files for conflict marker lines
(<<<<<<<, |||||||, =======, >>>>>>>) at line start, and lists unmerged paths.
With no PATH, searches the whole repository. Read-only.
Exit 0 = clean, 1 = markers or unmerged paths remain.
U
}
paths=()
for a in "$@"; do
  case "$a" in -h|--help) usage; exit 0 ;; -*) usage >&2; exit 2 ;; *) paths+=("$a") ;; esac
done

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "error: not a git repository" >&2; exit 2; }

bad=0
unmerged="$(git diff --name-only --diff-filter=U)"
if [ -n "$unmerged" ]; then
  echo "UNMERGED PATHS (run git add after resolving):"
  printf '%s\n' "$unmerged"
  bad=1
fi

# A bare ======= can be valid in reStructuredText or markdown underlines, so only
# flag it when an opening <<<<<<< marker also exists in the same file.
if [ "${#paths[@]}" -gt 0 ]; then
  files="$(git ls-files --cached --others --exclude-standard -- "${paths[@]}")"
else
  files="$(git ls-files --cached --others --exclude-standard)"
fi

hits=""
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  if grep -Iq '^<<<<<<< ' "$f" 2>/dev/null || grep -Iq '^>>>>>>> ' "$f" 2>/dev/null; then
    hits="$hits$(grep -InE '^(<<<<<<< |\|\|\|\|\|\|\| |=======$|>>>>>>> )' "$f" | sed "s|^|$f:|" | head -8)"$'\n'
  fi
done <<< "$files"

if [ -n "${hits//[$'\n']/}" ]; then
  echo "CONFLICT MARKERS:"
  printf '%s' "$hits" | sed '/^$/d' | head -60
  bad=1
fi

if [ "$bad" -eq 0 ]; then echo "clean: no markers, no unmerged paths"; fi
exit "$bad"
