#!/usr/bin/env bash
# Print the facts needed before committing: branch, status, identity, message style.
set -euo pipefail

usage() {
  cat <<'U'
Usage: repo-context.sh [-h]
Read-only. Run inside a git repository. Prints branch, status summary,
configured identity, and a guess of the message style from recent history.
U
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "error: not a git repository" >&2; exit 1; }

branch="$(git branch --show-current)"
echo "== branch: ${branch:-DETACHED HEAD}"
case "$branch" in main|master|develop|trunk) echo "WARNING: on a base branch; confirm the user wants to record changes here" ;; esac

echo "== status (short)"
git status --short
echo "== staged stat"
git diff --cached --stat
echo "== unstaged stat"
git diff --stat

echo "== identity"
echo "name:  $(git config user.name || echo '<unset>')"
echo "email: $(git config user.email || echo '<unset>')"

echo "== recent subjects"
git log --format='%s' -n 10 2>/dev/null || echo "(no history yet)"

total=0; conv=0; ticket=0
while IFS= read -r s; do
  total=$((total + 1))
  if printf '%s\n' "$s" | grep -qE '^(feat|fix|refactor|docs|test|chore|perf|build|ci|style|revert)(\([^)]+\))?!?: '; then conv=$((conv + 1)); fi
  if printf '%s\n' "$s" | grep -qE '^\[?[A-Z][A-Z0-9]+-[0-9]+\]?[: ]'; then ticket=$((ticket + 1)); fi
done < <(git log --format='%s' -n 20 2>/dev/null || true)

style="plain imperative sentence"
if [ "$total" -gt 0 ]; then
  [ $((conv * 2)) -ge "$total" ] && style="conventional (type(scope): subject)"
  [ $((ticket * 2)) -ge "$total" ] && style="ticket prefix (ABC-123: subject)"
fi
echo "== style guess: $style ($conv/$total conventional, $ticket/$total ticket)"

ticket_in_branch="$(printf '%s\n' "$branch" | grep -oE '[A-Za-z][A-Za-z0-9]+-[0-9]+' | head -1 || true)"
if [ -n "$ticket_in_branch" ]; then echo "== ticket in branch name: $ticket_in_branch"; fi

echo "== untracked and not ignored"
git ls-files --others --exclude-standard | head -50
