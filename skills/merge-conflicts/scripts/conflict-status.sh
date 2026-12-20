#!/usr/bin/env bash
# Report the in-progress git operation and every conflicted file, grouped by how to handle it.
set -euo pipefail

usage() {
  cat <<'U'
Usage: conflict-status.sh [-h]
Read-only. Run inside a repository. Prints:
  - the operation in progress (merge, rebase, cherry-pick, revert, stash pop leftovers)
  - the conflict kind per file (both modified, deleted by us/them, added by both, ...)
  - marker hunk count per source file
  - lockfiles and generated files (regenerate these with the tool, never edit by hand)
  - the detected stack and the matching lockfile commands
Exit 0 if there are no unmerged paths, 1 if conflicts remain.
U
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "error: not a git repository" >&2; exit 2; }
gitdir="$(git rev-parse --git-dir)"

op="none"
if [ -f "$gitdir/MERGE_HEAD" ]; then op="merge (incoming: $(git rev-parse --short MERGE_HEAD))"; fi
if [ -d "$gitdir/rebase-merge" ] || [ -d "$gitdir/rebase-apply" ]; then
  op="rebase"
  [ -f "$gitdir/rebase-merge/msgnum" ] && op="rebase (step $(cat "$gitdir/rebase-merge/msgnum") of $(cat "$gitdir/rebase-merge/end" 2>/dev/null || echo '?'))"
fi
if [ -f "$gitdir/CHERRY_PICK_HEAD" ]; then op="cherry-pick ($(git rev-parse --short CHERRY_PICK_HEAD))"; fi
if [ -f "$gitdir/REVERT_HEAD" ]; then op="revert ($(git rev-parse --short REVERT_HEAD))"; fi
echo "== operation: $op"
echo "== branch: $(git branch --show-current || true)"
echo "== conflictstyle: $(git config merge.conflictstyle || echo 'default (set diff3 or zdiff3 to see the base)')"

unmerged="$(git diff --name-only --diff-filter=U)"
if [ -z "$unmerged" ]; then
  echo "== no unmerged paths"
  if [ "$op" != "none" ]; then echo "NEXT: operation still in progress; stage resolved files and continue it"; fi
  exit 0
fi

echo "== conflict kinds (XY codes from git status)"
git status --porcelain | grep -E '^(DD|AU|UD|UA|DU|AA|UU) ' | while IFS= read -r line; do
  code="${line%% *}"
  case "$code" in
    UU) kind="both modified" ;;
    AA) kind="both added" ;;
    DU) kind="deleted by us, modified by them" ;;
    UD) kind="modified by us, deleted by them" ;;
    AU) kind="added by us" ;;
    UA) kind="added by them" ;;
    DD) kind="both deleted" ;;
    *) kind="other" ;;
  esac
  echo "$code  ${line#* }  ($kind)"
done

is_generated() {
  case "$1" in
    package-lock.json|*/package-lock.json|pnpm-lock.yaml|*/pnpm-lock.yaml|yarn.lock|*/yarn.lock|composer.lock|*/composer.lock|poetry.lock|*/poetry.lock|uv.lock|Cargo.lock|*/Cargo.lock|go.sum|*/go.sum|Gemfile.lock|*/Gemfile.lock|*.min.js|*.min.css|dist/*|*/dist/*|build/*|*/build/*) return 0 ;;
  esac
  return 1
}

echo "== source files (resolve by hand; hunks = conflict marker count)"
gen=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  if is_generated "$f"; then gen="$gen$f"$'\n'; continue; fi
  hunks=0
  if [ -f "$f" ]; then hunks="$(grep -c '^<<<<<<< ' "$f" || true)"; fi
  echo "$f  hunks=$hunks"
done <<< "$unmerged"

echo "== lockfiles and generated files (regenerate with the tool)"
if [ -n "$gen" ]; then printf '%s' "$gen"; else echo "(none)"; fi

echo "== detected stack and regenerate commands"
[ -f package.json ] && {
  if [ -f pnpm-lock.yaml ]; then echo "pnpm: pnpm install --lockfile-only"
  elif [ -f yarn.lock ]; then echo "yarn: yarn install"
  else echo "npm: npm install --package-lock-only"; fi
}
[ -f composer.json ] && echo "composer: composer update --lock"
[ -f poetry.lock ] && echo "poetry: poetry lock"
[ -f uv.lock ] && echo "uv: uv lock"
[ -f Cargo.toml ] && echo "cargo: cargo update -w"
[ -f go.mod ] && echo "go: go mod tidy"
[ -f Gemfile ] && echo "bundler: bundle lock"
true

echo "== sides"
git log --oneline --left-right --merge -n 10 2>/dev/null || true
exit 1
