---
name: shell-script
description: Writes and fixes robust, portable bash/zsh/sh scripts - installers, automation wrappers, CI helpers, cron jobs. Use when asked to "write a script", "automate this in bash", "fix this shell script" or "make it work on macOS and Linux". Not for Docker setup (docker-deploy) or env files (env-config).
---

# Shell Script

A shell script that is safe under strict mode, quoted correctly, idempotent, portable across macOS and Linux, shellcheck-clean and tested on edge input.

## Inputs to collect
- Read the existing script if fixing one; run `head -1 <file>` and `bash -n <file>`.
- Run `uname -s` and `command -v shellcheck shfmt bash zsh` to learn the platform and tools.
- Check conventions: `ls *.sh scripts/ bin/ Makefile 2>/dev/null` and how scripts are invoked (package.json scripts, CI files, cron).
- Establish: target shells (bash 3.2 on macOS vs bash 4+), inputs, outputs, side effects, whether it runs as root or in CI.
- For a new script, start from `assets/script-template.sh` (strict mode, usage, `--dry-run`, cleanup trap, argument parsing already wired); copy it, rename, fill `main`.
- Ask the user only if the script deletes data or targets a remote host and the scope is not stated.

## Procedure
1. Pick the shebang: `#!/usr/bin/env bash` by default; `#!/bin/sh` only if it must run on minimal systems, then avoid bashisms (`[[ ]]`, arrays, `local` outside functions).
2. Add `set -euo pipefail` and, when useful, `IFS=$'\n\t'`. For `sh` use `set -eu`.
3. Resolve the script directory: `SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"`. Do not use `readlink -f` (not on macOS by default).
4. Write `usage()` and parse arguments with `while`/`case`; support `-h|--help`, reject unknown flags with exit 2, check required args with `${VAR:?message}`.
5. Add helpers: `log() { printf '%s\n' "$*" >&2; }` and `die() { log "error: $*"; exit 1; }`.
6. Check dependencies up front: `command -v jq >/dev/null || die "jq required"`.
7. Create temp files with `tmp="$(mktemp -d)"` and `trap 'rm -rf "${tmp:?}"' EXIT`.
8. Quote every expansion: `"$var"`, `"${arr[@]}"`, `"$(cmd)"`. Use `[[ ]]` in bash, `printf` instead of `echo` for data, `$(...)` instead of backticks.
9. Make steps idempotent: `mkdir -p`, `ln -sfn`, `grep -q` before append, test before create.
10. Add `--dry-run`: wrap side effects in `run() { if [[ "${DRY_RUN:-0}" == "1" ]]; then log "+ $*"; else "$@"; fi; }`.
11. Handle portability (full GNU/BSD command table, bash 3.2 limits, platform detection in `references/portability.md`): `sed -i` differs (`sed -i ''` on BSD); prefer `sed ... > "$tmp" && mv "$tmp" "$file"` or detect with `uname`. Same care for `date -d`, `stat -c`, `xargs -r`, `grep -P`, `mktemp` templates.
12. For quoting, strict-mode holes, destructive-operation guards and idempotence patterns, read `references/safety-patterns.md`. Loop over files safely: `find ... -print0 | while IFS= read -r -d '' f; do ...; done` or `for f in ./*; do [[ -e $f ]] || continue`.
13. Use meaningful exit codes: 0 success, 1 runtime error, 2 usage error. Send errors to stderr.
14. Make it executable: `chmod +x <file>`.

## Verification
- Run `scripts/lint-sh.sh <file>`: it runs `bash -n`, shellcheck when installed, and greps for portability and safety pitfalls. Exit 0 required.
- Run `scripts/edge-cases.sh <file> <valid args>`: it exercises help, bad flag, missing file, spaces in paths, `--dry-run` and a double run in a throwaway directory. Read every exit code; `CRASH-LIKE` or `NOT IDEMPOTENT` lines are failures.
- `bash -n <file>` exits 0.
- `shellcheck <file>` reports no warnings; if shellcheck is missing, say so in the report and do not claim lint passed.
- Run `--help` and a bad-argument case; check exit codes with `echo $?`.
- Run with `--dry-run` and confirm nothing changed; run twice for real and confirm the second run changes nothing.
- Test with a path containing spaces, empty input, and a missing file.
- On macOS also run under `/bin/bash` (3.2) if bash 3.2 compatibility is required.

## Output
```
Script: <path> (<shell>, <N> lines)
Behavior: <one sentence>
Usage: <command line with flags>
Checks: bash -n <ok>, shellcheck <ok|not installed>, dry-run <ok>, edge cases <list>
Portability notes: <macOS/Linux differences handled>
```

## Rules
- NEVER use `eval`, parse `ls` output, or build commands from unquoted strings.
- NEVER run `rm -rf` on a variable without `${var:?}` guard and a path sanity check.
- NEVER hardcode secrets, tokens or passwords; read them from the environment.
- NEVER use `curl | sh` patterns in scripts you write.
- NEVER claim the script works without running it.
- Keep functions small, variables lowercase locals and UPPERCASE exported or constants.

## Common mistakes
- Unquoted `$var` → quote it; word splitting breaks on spaces.
- `cd dir; rm -rf *` → use `cd dir || exit 1` and guarded absolute paths.
- Relying on `set -e` inside `if`, `||` or pipelines → check exit codes explicitly where it is suppressed.
- GNU-only flags on macOS → feature-detect or use portable forms.
- `echo -e` or `echo "$data"` → use `printf '%s\n' "$data"`.
- `for f in $(ls)` → use globs or `find -print0`.
