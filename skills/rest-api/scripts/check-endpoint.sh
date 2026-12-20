#!/usr/bin/env bash
# Call an endpoint with curl and print status, timing, content type, key headers and a body preview.
set -euo pipefail
usage() {
  cat <<U
Usage: check-endpoint.sh METHOD URL [-H 'Header: v']... [-d 'json-body'] [-e EXPECTED_STATUS]
Example: check-endpoint.sh GET http://localhost:3000/orders?limit=2 -e 200
Exit code 0 if status matches EXPECTED_STATUS (or none given), 1 otherwise, 2 on usage error.
Never put real tokens in shell history: pass -H "Authorization: Bearer \$TOKEN" from an env var.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
[ $# -ge 2 ] || { usage; exit 2; }
method="$1"; url="$2"; shift 2
hdrs=(); body=""; expect=""
while [ $# -gt 0 ]; do
  case "$1" in
    -H) hdrs+=(-H "$2"); shift 2;;
    -d) body="$2"; shift 2;;
    -e) expect="$2"; shift 2;;
    *) usage; exit 2;;
  esac
done
tmp_h="$(mktemp)"; tmp_b="$(mktemp)"
trap 'rm -f "$tmp_h" "$tmp_b"' EXIT
args=(-sS --max-time 15 -X "$method" -D "$tmp_h" -o "$tmp_b" -w '%{http_code} %{time_total}')
[ -n "$body" ] && args+=(-H 'Content-Type: application/json' -d "$body")
out="$(curl "${args[@]}" ${hdrs[@]+"${hdrs[@]}"} "$url")" || { echo "curl failed"; exit 1; }
code="${out%% *}"; secs="${out##* }"
echo "status:       $code"
echo "time_s:       $secs"
for h in content-type location deprecation sunset link retry-after x-total-count www-authenticate; do
  v="$(grep -i "^$h:" "$tmp_h" | head -1 | tr -d '\r' || true)"
  [ -n "$v" ] && echo "header:       $v"
done
echo "body_bytes:   $(wc -c < "$tmp_b" | tr -d ' ')"
echo "body_preview: $(head -c 400 "$tmp_b" | tr '\n' ' ')"
if grep -qiE 'node_modules|\.php on line|Traceback|SQLSTATE|at .*\(.*:[0-9]+:[0-9]+\)' "$tmp_b"; then
  echo "WARNING: body looks like it leaks internals (stack trace/SQL/path)"
fi
if [ -n "$expect" ] && [ "$code" != "$expect" ]; then echo "FAIL: expected $expect"; exit 1; fi
exit 0
