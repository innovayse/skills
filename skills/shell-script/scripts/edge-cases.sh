#!/usr/bin/env bash
# Run a script through the standard edge-case battery and report exit codes.
set -euo pipefail

usage() {
  cat <<'U'
Usage: edge-cases.sh SCRIPT [ARGS_FOR_VALID_RUN ...] [-h]
Runs SCRIPT in a throwaway directory and prints the exit code for each case:
  help           SCRIPT --help                (expect 0)
  bad-flag       SCRIPT --no-such-flag        (expect 2)
  no-args        SCRIPT                       (informational)
  missing-file   SCRIPT <nonexistent path>    (expect non-zero, not a crash trace)
  spaces         SCRIPT "<dir with spaces>/file name.txt" (informational)
  dry-run        SCRIPT --dry-run ARGS        (only if ARGS given; reports changes in the temp dir)
  twice          SCRIPT ARGS run two times    (only if ARGS given; second run should change nothing)
The script must support --help. Never run this on a script that touches paths outside
its arguments or contacts remote hosts. Exit 0 always unless usage is wrong.
U
}
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  "") usage >&2; exit 2 ;;
esac

script="$1"; shift
[ -f "$script" ] || { echo "error: no such script: $script" >&2; exit 2; }
script="$(cd "$(dirname "$script")" && pwd)/$(basename "$script")"

work="$(mktemp -d "${TMPDIR:-/tmp}/edge.XXXXXX")"
trap 'rm -rf "${work:?}"' EXIT
mkdir -p "$work/dir with spaces"
printf 'sample\n' > "$work/dir with spaces/file name.txt"
cd "$work"

run_case() { # label expectation cmd...
  local label="$1" expect="$2"; shift 2
  local rc=0
  "$@" >"$work/out.$label" 2>"$work/err.$label" </dev/null || rc=$?
  printf '%-13s exit=%-3s expect=%-8s' "$label" "$rc" "$expect"
  if grep -qE 'unbound variable|syntax error|command not found|bad substitution' "$work/err.$label"; then
    printf ' CRASH-LIKE: %s' "$(grep -E 'unbound variable|syntax error|command not found|bad substitution' "$work/err.$label" | head -1)"
  fi
  printf '\n'
}

run_case help 0 "$script" --help
run_case bad-flag 2 "$script" --no-such-flag
run_case no-args any "$script"
run_case missing-file nonzero "$script" "$work/does-not-exist"
run_case spaces any "$script" "$work/dir with spaces/file name.txt"

if [ "$#" -gt 0 ]; then
  before="$(find "$work" -type f ! -name 'out.*' ! -name 'err.*' -exec cksum {} + | sort | cksum)"
  run_case dry-run 0 "$script" --dry-run "$@"
  after="$(find "$work" -type f ! -name 'out.*' ! -name 'err.*' -exec cksum {} + | sort | cksum)"
  if [ "$before" = "$after" ]; then echo "dry-run       no files changed: ok"; else echo "dry-run       FILES CHANGED under --dry-run"; fi
  run_case first 0 "$script" "$@"
  mid="$(find "$work" -type f ! -name 'out.*' ! -name 'err.*' -exec cksum {} + | sort | cksum)"
  run_case second 0 "$script" "$@"
  end="$(find "$work" -type f ! -name 'out.*' ! -name 'err.*' -exec cksum {} + | sort | cksum)"
  if [ "$mid" = "$end" ]; then echo "twice         second run changed nothing: ok"; else echo "twice         NOT IDEMPOTENT: second run changed files"; fi
else
  echo "dry-run/twice skipped: pass valid ARGS after the script path to enable"
fi
