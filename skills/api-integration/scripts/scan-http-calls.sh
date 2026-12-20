#!/usr/bin/env bash
# Find outbound HTTP call sites and flag files that show no timeout setting.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: scan-http-calls.sh [dir]"
  echo "Lists files with outbound HTTP calls (fetch, axios, got, requests, httpx, Guzzle, http.Client, reqwest, HttpClient)"
  echo "and marks each as OK (timeout keyword present) or NO-TIMEOUT. Heuristic, read-only."
  exit 0
fi
dir="${1:-.}"
call='(\bfetch\(|axios[.(]|\bgot[.(]|requests\.(get|post|put|patch|delete|request)|httpx\.|urllib\.request|Guzzle|Http::(get|post|put|patch|delete|withHeaders)|http\.(Get|Post|NewRequest|Client)|reqwest::|HttpClient|curl_exec|node-fetch|undici)'
tmo='(timeout|Timeout|AbortSignal\.timeout|AbortController|signal:|connect_timeout|read_timeout|deadline|context\.WithTimeout|WithTimeout)'
files="$(grep -rlE --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor --exclude-dir=dist --exclude-dir=build --exclude-dir=__pycache__ --exclude-dir=.venv \
  --include='*.js' --include='*.ts' --include='*.mjs' --include='*.tsx' --include='*.php' --include='*.py' --include='*.go' --include='*.rb' --include='*.java' --include='*.kt' --include='*.cs' --include='*.rs' \
  -e "$call" "$dir" 2>/dev/null || true)"
[ -n "$files" ] || { echo "no outbound HTTP call sites found"; exit 0; }
printf '%s\n' "$files" | while IFS= read -r f; do
  n="$(grep -cE -e "$call" "$f" || true)"
  if grep -qE -e "$tmo" "$f"; then s="OK"; else s="NO-TIMEOUT"; fi
  printf '%-11s calls=%-3s %s\n' "$s" "$n" "$f"
done
