#!/usr/bin/env bash
# Scan added lines in the git diff (working tree + staged) for debug leftovers.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: find-debug-leftovers.sh [git-diff-args...]"
  echo "Default scans 'git diff HEAD'. Example: find-debug-leftovers.sh main...HEAD"
  echo "Prints added lines that contain debug statements. Exit 1 if any found, 0 if clean. Read-only."
  exit 0
fi
git rev-parse --git-dir >/dev/null 2>&1 || { echo "not a git repository"; exit 2; }
if [ $# -eq 0 ]; then set -- HEAD; fi
pattern='console\.(log|debug|trace)|debugger[;( ]|\bdd\(|\bdump\(|var_dump\(|print_r\(|error_log\(|\bpdb\b|breakpoint\(\)|import ipdb|\bprint\(|fmt\.Print(ln|f)?\(|dbg!\(|println!\(|TODO.?remove|XXX|DEBUG'
out=$(git diff -U0 "$@" | awk '
  /^\+\+\+ b\// { file=substr($0,7); next }
  /^@@/ { match($0,/\+[0-9]+/); line=substr($0,RSTART+1,RLENGTH-1)+0; next }
  /^\+/ { print file ":" line ": " substr($0,2); line++ }
' | grep -E "$pattern" || true)
if [ -n "$out" ]; then
  echo "$out"
  echo "--- review each hit: remove if temporary, keep if intentional logging"
  exit 1
fi
echo "clean: no debug leftovers in added lines"
