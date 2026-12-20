#!/usr/bin/env bash
# Summarize what a change touches: base, commits, changed files grouped by kind, risk flags.
set -euo pipefail
usage() { cat <<'U'
Usage: change-scope.sh [base-ref]
Without base-ref: summarizes uncommitted changes (staged + unstaged).
With base-ref (e.g. origin/main): summarizes base-ref...HEAD.
Read-only. Run inside a git repository.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
git rev-parse --git-dir >/dev/null 2>&1 || { echo "Not a git repository" >&2; exit 1; }
base="${1:-}"
if [ -n "$base" ]; then
  range="$base...HEAD"
  echo "== Range: $range"
  echo "== Commits"; git log --oneline "$base..HEAD" | head -50
  files=$(git diff --name-status "$range")
  stat=$(git diff --stat "$range" | tail -1)
else
  echo "== Uncommitted changes"
  files=$( { git diff --name-status; git diff --cached --name-status; } | sort -u)
  untracked=$(git ls-files --others --exclude-standard)
  stat=$( { git diff --stat; git diff --cached --stat; } | tail -1)
fi
echo "== Totals: ${stat:-none}"
echo "== Files (status path)"
printf '%s\n' "$files"
[ -n "${untracked:-}" ] && { echo "== Untracked (not in diff, read them)"; printf '%s\n' "$untracked"; }

paths=$(printf '%s\n' "$files" | awk '{print $NF}')
group() { # label regex
  m=$(printf '%s\n' "$paths" | grep -E "$2" || true)
  [ -n "$m" ] && { echo "== $1"; printf '%s\n' "$m"; }
  return 0
}
group "Tests" '(^|/)(tests?|__tests__|spec)(/|$)|\.(test|spec)\.[a-z]+$|_test\.(go|py)$|Test\.php$'
group "Migrations / schema" '(^|/)(migrations?|db/migrate|prisma|alembic)(/|$)|schema\.(sql|prisma)$|\.sql$'
group "Dependency manifests / lockfiles" '(package(-lock)?\.json|pnpm-lock\.yaml|yarn\.lock|composer\.(json|lock)|poetry\.lock|requirements.*\.txt|go\.(mod|sum)|Cargo\.(toml|lock))$'
group "Config / CI / infra" '(^|/)(\.github|\.gitlab|docker|k8s|terraform)(/|$)|Dockerfile|docker-compose|\.ya?ml$|\.env'
group "Docs" '\.(md|rst|txt)$'
echo "== Risk flags"
flag=0
if printf '%s\n' "$files" | grep -q '^D'; then echo "- Deleted files: check removed behavior and remaining references"; flag=1; fi
if printf '%s\n' "$files" | grep -q '^R'; then echo "- Renamed files: grep for old paths in configs and imports"; flag=1; fi
tc=$(printf '%s\n' "$paths" | grep -cE '\.(test|spec)\.|_test\.|Test\.php$|(^|/)tests?/' || true)
sc=$(printf '%s\n' "$paths" | grep -vcE '\.(test|spec)\.|_test\.|Test\.php$|(^|/)tests?/|\.(md|rst|txt|lock)$' || true)
if [ "${tc:-0}" -eq 0 ] && [ "${sc:-0}" -gt 0 ]; then echo "- Source changed with no test files changed"; flag=1; fi
big=$( (if [ -n "$base" ]; then git diff --numstat "$range"; else git diff --numstat; git diff --cached --numstat; fi) | awk '$1+$2>400 {print $3" ("$1"+"$2" lines)"}')
[ -n "$big" ] && { echo "- Large file diffs (read in full, in pieces):"; printf '%s\n' "$big" | sed 's/^/    /'; flag=1; }
[ "$flag" -eq 0 ] && echo "- none"
exit 0
