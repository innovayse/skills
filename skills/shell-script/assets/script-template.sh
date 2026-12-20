#!/usr/bin/env bash
# NAME: one-line description of what this script does.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
readonly PROG="${0##*/}"

DRY_RUN=0
VERBOSE=0

usage() {
  cat <<EOF
Usage: $PROG [options] <input>

One paragraph describing the behavior and side effects.

Options:
  -n, --dry-run   print actions without performing them
  -v, --verbose   print extra progress to stderr
  -h, --help      show this help

Exit codes: 0 success, 1 runtime error, 2 usage error.
EOF
}

log() { printf '%s\n' "$*" >&2; }
debug() { if [[ "$VERBOSE" == "1" ]]; then log "debug: $*"; fi; }
die() { log "error: $*"; exit 1; }
usage_error() { log "error: $*"; usage >&2; exit 2; }

# Run a side-effecting command, or only print it under --dry-run.
run() {
  if [[ "$DRY_RUN" == "1" ]]; then
    log "+ $*"
  else
    "$@"
  fi
}

require() {
  local cmd
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || die "missing dependency: $cmd"
  done
}

tmp=""
cleanup() {
  if [[ -n "$tmp" && -d "$tmp" ]]; then rm -rf "${tmp:?}"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

parse_args() {
  local positional=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help) usage; exit 0 ;;
      -n|--dry-run) DRY_RUN=1 ;;
      -v|--verbose) VERBOSE=1 ;;
      --) shift; positional+=("$@"); break ;;
      -*) usage_error "unknown option: $1" ;;
      *) positional+=("$1") ;;
    esac
    shift
  done
  [[ ${#positional[@]} -ge 1 ]] || usage_error "missing <input>"
  INPUT="${positional[0]}"
}

main() {
  parse_args "$@"
  require awk
  [[ -e "$INPUT" ]] || die "no such file: $INPUT"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/${PROG}.XXXXXX")"
  debug "workdir $tmp"

  # Work goes here. Keep each step idempotent and wrap side effects in run().
  run printf 'would process %s\n' "$INPUT"
}

main "$@"
