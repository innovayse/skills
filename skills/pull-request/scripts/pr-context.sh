#!/usr/bin/env bash
# Collect everything needed to write a pull request: host, base, commits, diff stat, template, existing PR.
set -euo pipefail

usage() {
  cat <<'U'
Usage: pr-context.sh [-b BASE] [-h]
  -b BASE   base branch to compare against (default: auto-detected)
Read-only. Prints host, branch, base guess, divergence, commits, changed files,
PR template path and whether a PR already exists for this branch.
U
}
base=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -b) [ $# -ge 2 ] || { usage >&2; exit 2; }; base="$2"; shift 2 ;;
    *) usage >&2; exit 2 ;;
  esac
done

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "error: not a git repository" >&2; exit 1; }

branch="$(git branch --show-current)"
remote="$(git remote | head -1)"
url="$(git remote get-url "${remote:-origin}" 2>/dev/null || true)"
host="unknown"
case "$url" in *github.com*) host="github (gh)" ;; *gitlab*) host="gitlab (glab)" ;; *bitbucket*) host="bitbucket (no CLI; use the web compare URL)" ;; esac

echo "== branch: ${branch:-DETACHED HEAD}"
echo "== remote: ${remote:-<none>} $url"
echo "== host: $host"

# Base detection order: explicit flag, remote HEAD, gh, develop, main, master.
if [ -z "$base" ]; then
  base="$(git symbolic-ref --quiet --short "refs/remotes/${remote:-origin}/HEAD" 2>/dev/null | sed "s|^${remote:-origin}/||" || true)"
fi
if [ -z "$base" ] && command -v gh >/dev/null 2>&1; then
  base="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null || true)"
fi
if [ -z "$base" ]; then
  for c in develop main master; do
    if git show-ref --verify --quiet "refs/remotes/${remote:-origin}/$c" || git show-ref --verify --quiet "refs/heads/$c"; then base="$c"; break; fi
  done
fi
echo "== base (guess): ${base:-<unknown>}"
has_develop=0
git show-ref --verify --quiet "refs/remotes/${remote:-origin}/develop" && has_develop=1
if [ "$has_develop" -eq 1 ] && [ "$base" != "develop" ]; then
  echo "NOTE: a develop branch exists; check CONTRIBUTING or merged PR history before targeting $base"
fi
case "$branch" in "$base"|main|master|develop) echo "WARNING: current branch is a base branch; do not open a PR from it" ;; esac

echo "== working tree"
status="$(git status --short)"
if [ -n "$status" ]; then echo "UNCOMMITTED CHANGES:"; printf '%s\n' "$status"; else echo "clean"; fi

[ -n "$base" ] || exit 0
ref="$base"
git show-ref --verify --quiet "refs/remotes/${remote:-origin}/$base" && ref="${remote:-origin}/$base"

echo "== upstream"
git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null || echo "(no upstream set; first push needs -u)"

echo "== base moved since branch point (commits on $ref not in HEAD, local refs only; run git fetch first)"
git log --oneline "HEAD..$ref" 2>/dev/null | head -20 || true

echo "== commits ($ref..HEAD)"
git log --oneline --no-merges "$ref..HEAD" 2>/dev/null || true
echo "== files changed ($ref...HEAD)"
git diff --stat "$ref...HEAD" 2>/dev/null | tail -40 || true

echo "== PR template"
found=0
for t in .github/pull_request_template.md .github/PULL_REQUEST_TEMPLATE.md docs/pull_request_template.md pull_request_template.md .gitlab/merge_request_templates/Default.md; do
  if [ -f "$t" ]; then echo "$t"; found=1; fi
done
if [ -d .github/PULL_REQUEST_TEMPLATE ]; then ls .github/PULL_REQUEST_TEMPLATE; found=1; fi
[ "$found" -eq 1 ] || echo "(none; use assets/pr-body-template.md)"

echo "== existing PR for this branch"
if command -v gh >/dev/null 2>&1 && [ "${host%% *}" = "github" ]; then
  gh pr list --head "$branch" --state all --json number,state,url,title 2>/dev/null || echo "(gh unavailable or not authenticated)"
elif command -v glab >/dev/null 2>&1 && [ "${host%% *}" = "gitlab" ]; then
  glab mr list --source-branch "$branch" 2>/dev/null || echo "(glab unavailable or not authenticated)"
else
  echo "(no CLI for this host)"
fi
