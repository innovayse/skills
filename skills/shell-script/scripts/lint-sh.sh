#!/usr/bin/env bash
# Lint shell scripts: syntax, shellcheck (if installed), and common portability and safety pitfalls.
set -euo pipefail

usage() {
  cat <<'U'
Usage: lint-sh.sh FILE [FILE ...] [-h]
For each file runs:
  1. bash -n (or sh -n when the shebang is /bin/sh)
  2. shellcheck, if installed (otherwise says so)
  3. pattern checks: missing strict mode, GNU-only flags, eval, ls parsing, echo -e,
     backticks, unguarded rm -rf, curl piped to a shell, hardcoded secrets
Read-only. Exit 0 = no findings, 1 = findings, 2 = usage error.
U
}
files=()
for a in "$@"; do
  case "$a" in -h|--help) usage; exit 0 ;; -*) usage >&2; exit 2 ;; *) files+=("$a") ;; esac
done
[ "${#files[@]}" -gt 0 ] || { usage >&2; exit 2; }

bad=0
note() { printf '%s:%s: %s\n' "$1" "$2" "$3"; bad=1; }

scan() { # file regex message
  local f="$1" re="$2" msg="$3" hits
  hits="$(grep -nE "$re" "$f" | grep -vE '^[0-9]+:[[:space:]]*#' | head -5 || true)"
  if [ -n "$hits" ]; then
    while IFS= read -r h; do note "$f" "${h%%:*}" "$msg"; done <<< "$hits"
  fi
}

have_shellcheck=0
command -v shellcheck >/dev/null 2>&1 && have_shellcheck=1

for f in "${files[@]}"; do
  [ -f "$f" ] || { echo "$f: no such file"; bad=1; continue; }
  shebang="$(head -1 "$f")"
  shell=bash
  case "$shebang" in *"/sh"|*"env sh"*) shell=sh ;; esac
  case "$shebang" in "#!"*) ;; *) note "$f" 1 "missing shebang" ;; esac

  if ! synerr="$("$shell" -n "$f" 2>&1)"; then
    note "$f" 0 "syntax error: $(printf '%s\n' "$synerr" | head -1)"
  fi

  if [ "$have_shellcheck" -eq 1 ]; then
    if ! shellcheck "$f"; then bad=1; fi
  else
    echo "$f: shellcheck not installed; lint not verified"
  fi

  if [ "$shell" = bash ]; then
    grep -qE '^set -[a-z]*e[a-z]*u|^set -euo pipefail|^set -o errexit' "$f" || note "$f" 1 "no strict mode (set -euo pipefail)"
  else
    grep -qE '^set -[a-z]*e' "$f" || note "$f" 1 "no set -e / set -eu"
  fi

  scan "$f" '\beval\b' "eval: avoid; build argument arrays instead"
  scan "$f" '(for [a-z_]+ in \$\(ls|\$\(ls |`ls )' "parsing ls output; use globs or find -print0"
  scan "$f" '\becho -[ne]' "echo -e/-n is not portable; use printf"
  scan "$f" '`[^`]+`' "backticks; use \$(...)"
  scan "$f" 'sed -i( |$)' "sed -i differs on BSD/macOS (needs a suffix argument); write to a temp file and mv"
  scan "$f" '\breadlink -f\b' "readlink -f missing on older macOS; use cd/pwd"
  scan "$f" '\bdate -d\b' "date -d is GNU-only; branch on uname or use date -j -f on BSD"
  scan "$f" '\bstat -c\b' "stat -c is GNU-only; BSD uses stat -f"
  scan "$f" '\bgrep -[a-zA-Z]*P' "grep -P is GNU-only; use grep -E"
  scan "$f" '\bxargs -r\b' "xargs -r is GNU-only; guard for empty input instead"
  scan "$f" '(curl|wget)[^|]*\|[[:space:]]*(sudo )?(ba|z)?sh' "download piped to a shell"
  scan "$f" 'rm -rf? +("?\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"?( |$)|/( |$))' "rm -rf on an unguarded variable or root; use \${var:?} and check the path"
  scan "$f" '(password|passwd|secret|token|api_?key)=["'"'"'][^$"'"'"'][^"'"'"']{5,}' "possible hardcoded secret"
  if [ "$shell" = sh ]; then
    scan "$f" '(\[\[|\bfunction [a-z_]+|\blocal -a|declare -[aA]|\(\( )' "bashism in a #!/bin/sh script"
  fi
done

if [ "$bad" -eq 0 ]; then echo "ok: no findings"; fi
exit "$bad"
