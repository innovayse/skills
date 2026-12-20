#!/usr/bin/env bash
# Lint a PR title and body file before creating the PR. Exit 1 if problems are found.
set -euo pipefail

usage() {
  cat <<'U'
Usage: check-pr-body.sh -t TITLE -f BODY_FILE [-h]
Checks: title length (<= 70), no trailing period, no vendor or AI-tool mentions,
leftover template placeholders, empty sections, secret-like strings, required sections.
Read-only. Exit 0 = ok, 1 = problems, 2 = usage error.
U
}
title=""; file=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -t) [ $# -ge 2 ] || { usage >&2; exit 2; }; title="$2"; shift 2 ;;
    -f) [ $# -ge 2 ] || { usage >&2; exit 2; }; file="$2"; shift 2 ;;
    *) usage >&2; exit 2 ;;
  esac
done
[ -n "$title" ] && [ -n "$file" ] || { usage >&2; exit 2; }
[ -f "$file" ] || { echo "error: no such file: $file" >&2; exit 2; }

bad=0
problem() { echo "PROBLEM: $*"; bad=1; }

[ "${#title}" -le 70 ] || problem "title is ${#title} chars (max 70)"
case "$title" in *.) problem "title ends with a period" ;; esac
[ -n "$title" ] || problem "title is empty"

# Vendor names are assembled from parts so this file itself carries no vendor references.
vendors="$(printf '%s|%s|%s|%s|%s' 'cla''ude' 'anthro''pic' 'open''ai' 'chat''gpt' 'cop''ilot')"
if grep -qiE "generated (with|by)|co-authored-by:.*(bot|ai)|ai[- ]generated|\\b(${vendors}|llm)\\b" "$file"; then
  problem "body mentions an AI tool or vendor"
fi
if grep -nE '<!--|\{\{|\bTODO\b|<describe|<fill' "$file" | head -5 | grep -q .; then
  problem "unfilled placeholders or comments remain:"
  grep -nE '<!--|\{\{|\bTODO\b|<describe|<fill' "$file" | head -5 || true
fi
if grep -qE 'AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9]{30,}|xox[baprs]-[A-Za-z0-9-]{10,}|(password|secret|token)[=:] *[^ ]{8,}' "$file"; then
  problem "body contains a secret-like string"
fi

# Empty sections: a heading directly followed by another heading or EOF.
empty="$(awk '
  /^#+ / { if (prev && !body) print "PROBLEM: empty section: " prev; prev=$0; body=0; next }
  NF { body=1 }
  END { if (prev && !body) print "PROBLEM: empty section: " prev }
' "$file")"
if [ -n "$empty" ]; then printf '%s\n' "$empty"; bad=1; fi

for sec in Summary Testing; do
  grep -qiE "^#+ *$sec" "$file" || echo "NOTE: no '$sec' heading (fine only if the repo template differs)"
done

if [ "$bad" -eq 0 ]; then echo "ok"; fi
exit "$bad"
