#!/usr/bin/env bash
# Summarize what changed since the last tag and suggest a semver bump.
set -euo pipefail

usage() {
  cat <<'U'
Usage: release-context.sh [-s SINCE_REF] [-h]
  -s REF   compare against REF instead of the latest reachable tag
Read-only. Prints: branch, cleanliness, last tag and tag prefix, commit count,
commits grouped by conventional type, breaking-change signals, a suggested bump
and the next version. The suggestion is a starting point; read the commits.
U
}
since=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -s) [ $# -ge 2 ] || { usage >&2; exit 2; }; since="$2"; shift 2 ;;
    *) usage >&2; exit 2 ;;
  esac
done

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "error: not a git repository" >&2; exit 2; }

git rev-parse -q --verify HEAD >/dev/null || { echo "error: repository has no commits yet" >&2; exit 1; }
echo "== branch: $(git branch --show-current)"
if [ -n "$(git status --porcelain)" ]; then echo "WARNING: working tree is dirty; a release needs a clean tree"; else echo "tree: clean"; fi

last="$since"
if [ -z "$last" ]; then last="$(git describe --tags --abbrev=0 2>/dev/null || true)"; fi
if [ -z "$last" ]; then
  echo "== no tags: treat as first release"
  range="HEAD"
else
  echo "== last tag: $last ($(git log -1 --format=%cs "$last"))"
  range="$last..HEAD"
fi

prefix=""
newest="$(git tag --sort=-v:refname | head -1 || true)"
case "$newest" in v[0-9]*) prefix="v" ;; esac
echo "== tag prefix: '${prefix}' (recent tags: $(git tag --sort=-v:refname | head -5 | tr '\n' ' '))"

count="$(git rev-list --count --no-merges "$range")"
echo "== commits since: $count"
if [ "$count" -eq 0 ]; then echo "nothing to release"; exit 0; fi

feat=0; fix=0; other=0
out_feat=""; out_fix=""; out_other=""
while IFS= read -r line; do
  [ -n "$line" ] || continue
  subj="${line#* }"
  case "$subj" in
    feat*) feat=$((feat + 1)); out_feat="$out_feat  $line"$'\n' ;;
    fix*|perf*) fix=$((fix + 1)); out_fix="$out_fix  $line"$'\n' ;;
    *) other=$((other + 1)); out_other="$out_other  $line"$'\n' ;;
  esac
done < <(git log --no-merges --format='%h %s' "$range")

# Breaking: "type!:" or "type(scope)!:" subjects, plus BREAKING CHANGE footers.
out_brk="$( { git log --no-merges --format='%h %s' "$range" | grep -E '^[0-9a-f]+ [a-z]+(\([^)]+\))?!: ' || true
              git log --no-merges --grep='BREAKING CHANGE' --format='%h %s' "$range" || true; } | sort -u )"
breaking=0
if [ -n "$out_brk" ]; then breaking="$(printf '%s\n' "$out_brk" | wc -l | tr -d ' ')"; out_brk="$(printf '%s\n' "$out_brk" | sed 's/^/  /')"$'\n'; fi

echo "== breaking signals ($breaking)"; printf '%s' "$out_brk"
echo "== features ($feat)"; printf '%s' "$out_feat"
echo "== fixes and perf ($fix)"; printf '%s' "$out_fix"
echo "== other ($other; chore, docs, ci, refactor, unprefixed; check each for user impact)"; printf '%s' "$out_other"

echo "== removed or renamed files since $last (public API hint)"
git diff --name-status --diff-filter=DR "$range" 2>/dev/null | head -15 || true

cur="${last#v}"
if printf '%s\n' "$cur" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+'; then
  major="${cur%%.*}"; rest="${cur#*.}"; minor="${rest%%.*}"; patch="${rest#*.}"; patch="${patch%%[!0-9]*}"
  if [ "$breaking" -gt 0 ]; then
    if [ "$major" -eq 0 ]; then bump="minor (0.x: breaking bumps minor)"; next="0.$((minor + 1)).0"
    else bump="major"; next="$((major + 1)).0.0"; fi
  elif [ "$feat" -gt 0 ]; then bump="minor"; next="$major.$((minor + 1)).0"
  else bump="patch"; next="$major.$minor.$((patch + 1))"; fi
  echo "== suggested bump: $bump -> ${prefix}${next}"
  if git rev-parse -q --verify "refs/tags/${prefix}${next}" >/dev/null; then echo "WARNING: tag ${prefix}${next} already exists"; fi
else
  echo "== suggested version: ${prefix}0.1.0 or ${prefix}1.0.0 (first release; ask the user)"
fi
