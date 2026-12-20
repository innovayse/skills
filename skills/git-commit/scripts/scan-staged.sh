#!/usr/bin/env bash
# Scan staged changes for secrets and junk files. Exit 1 if anything suspicious is found.
set -euo pipefail

usage() {
  cat <<'U'
Usage: scan-staged.sh [-a] [-h]
  (default)  scan the staged set (git diff --cached)
  -a         also scan the unstaged working-tree diff and untracked files
Read-only. Exit 0 = clean, 1 = findings, 2 = usage error.
U
}
all=0
case "${1:-}" in -h|--help) usage; exit 0 ;; -a) all=1 ;; "") ;; *) usage >&2; exit 2 ;; esac

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "error: not a git repository" >&2; exit 2; }

found=0
report() { echo "FOUND: $*"; found=1; }

files="$(git diff --cached --name-only --diff-filter=ACMR)"
if [ "$all" -eq 1 ]; then
  files="$(printf '%s\n%s\n%s\n' "$files" "$(git diff --name-only --diff-filter=ACMR)" "$(git ls-files --others --exclude-standard)" | sort -u | sed '/^$/d')"
fi

# 1. Suspicious file names
while IFS= read -r f; do
  [ -n "$f" ] || continue
  case "$f" in
    .env|.env.*|*/.env|*/.env.*)
      case "$f" in *.example|*.sample|*.template) ;; *) report "env file: $f" ;; esac ;;
    *.pem|*.key|*.p12|*.pfx|*.keystore|*.jks|*id_rsa*|*id_ed25519*|*credentials*|*.kdbx)
      report "key or credential file: $f" ;;
    node_modules/*|*/node_modules/*|dist/*|build/*|.next/*|__pycache__/*|*.pyc|.DS_Store|*/.DS_Store|*.log|*.swp)
      report "generated or junk file: $f" ;;
  esac
done <<< "$files"

# 2. Secret-looking content in added lines
if [ "$all" -eq 1 ]; then
  diff_text="$(git diff --cached -U0; git diff -U0)"
else
  diff_text="$(git diff --cached -U0)"
fi
patterns='AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9]{30,}|xox[baprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_-]{35}|(api[_-]?key|secret|token|passwd|password)["'"'"' ]*[:=]["'"'"' ]*[A-Za-z0-9/+_=.-]{12,}'
hits="$(printf '%s\n' "$diff_text" | grep -E '^\+[^+]' | grep -iE "$patterns" || true)"
if [ -n "$hits" ]; then
  echo "FOUND: secret-like added lines (values masked):"
  printf '%s\n' "$hits" | sed -E 's|([:=]["'"'"' ]*)[A-Za-z0-9/+_=.-]{12,}|\1<masked>|' | head -20
  found=1
fi

# 3. Large files
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] || continue
  size="$(wc -c < "$f" | tr -d ' ')"
  if [ "$size" -gt 1048576 ]; then report "large file (>1 MiB): $f"; fi
done <<< "$files"

# 4. Whitespace errors and leftover conflict markers
if ! git diff --cached --check >/dev/null 2>&1; then
  echo "FOUND: whitespace or conflict-marker problems:"
  git diff --cached --check | head -10 || true
  found=1
fi

if [ "$found" -eq 0 ]; then echo "clean: no findings"; fi
exit "$found"
