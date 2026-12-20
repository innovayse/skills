# Safety patterns and pitfalls

Open this file at Procedure steps 2, 7, 8, 12 or when a script has a failing or surprising behavior.

## Strict mode and its holes
`set -euo pipefail` means: exit on error (`-e`), error on unset variables (`-u`), fail a pipeline if any stage fails (`pipefail`). `-e` is suppressed in:
- conditions: `if cmd`, `while cmd`, `cmd && other`, `cmd || other`
- any command whose result is negated with `!`
- a function called in those contexts (its inner failures no longer abort)
- command substitutions inside assignments with `local`: `local x="$(false)"` hides the failure. Declare first: `local x; x="$(cmd)"`.
Check the status explicitly where it matters: `if ! out="$(cmd)"; then die "cmd failed"; fi`.

`set -u` and arrays: bash 3.2 treats `"${arr[@]}"` on an empty array as unset. Use `${arr[@]+"${arr[@]}"}` for bash 3.2 compatibility.

`pipefail` and `grep`: `grep` exits 1 on no match, which kills the script in a pipeline. Write `grep ... || true` when "no match" is acceptable.

`head` closing a pipe gives the upstream command SIGPIPE (exit 141) under `pipefail`. Use `|| true` or restructure.

## Quoting
| Wrong | Right | Why |
|---|---|---|
| `rm $file` | `rm -- "$file"` | spaces, globs, leading dash |
| `for f in $(ls)` | `for f in ./*; do [[ -e $f ]] \|\| continue` | filenames with spaces |
| `cmd $args` | `cmd "${args[@]}"` | build arguments as an array |
| `[ $a = $b ]` | `[[ $a == "$b" ]]` | empty values, pattern matching on the right side |
| `echo $var` | `printf '%s\n' "$var"` | `-n`, `-e`, backslashes |
| `` `cmd` `` | `$(cmd)` | nesting and readability |
| `cd dir; rm -rf *` | `cd dir \|\| exit 1` and an absolute guarded path | a failed `cd` deletes the wrong place |
In `[[ ]]` the right side of `==` is a pattern when unquoted; quote it for literal comparison. Do not quote the right side of `=~`.

## Safe file loops
```
find "$dir" -type f -name '*.log' -print0 | while IFS= read -r -d '' f; do
  process "$f"
done
```
The loop body runs in a subshell, so variables set inside are lost. To keep them, use process substitution: `while IFS= read -r -d '' f; do ...; done < <(find "$dir" -type f -print0)`. Process substitution is bash, not POSIX sh.
Reading lines: `while IFS= read -r line; do ...; done < "$file"`. Always `-r`, always `IFS=`. The last line without a newline needs `|| [[ -n $line ]]`.

## Destructive operations
```
target="${1:?target directory required}"
case "$target" in
  /|""|"$HOME"|/usr|/etc|/var) die "refusing to delete $target" ;;
esac
[[ -d $target ]] || die "not a directory: $target"
rm -rf -- "${target:?}"
```
- Prefer moving to a trash or backup path when the data is not regenerable.
- Print what will be deleted under `--dry-run`.
- Never delete based on a path built from unvalidated input or an unset variable.

## Temp files and cleanup
```
tmp="$(mktemp -d "${TMPDIR:-/tmp}/name.XXXXXX")"
trap 'rm -rf "${tmp:?}"' EXIT
```
`EXIT` also fires on `exit` and, in bash, on errors with `set -e`. For Ctrl-C add `trap 'exit 130' INT` so the EXIT trap runs. Never use predictable names in `/tmp` (`/tmp/out.txt`).

## Idempotence
| Action | Idempotent form |
|---|---|
| Create directory | `mkdir -p` |
| Symlink | `ln -sfn target link` |
| Append a line | `grep -qxF "$line" "$file" \|\| printf '%s\n' "$line" >> "$file"` |
| Replace a block | write the full desired file to a temp path, `cmp -s` against the target, `mv` only if different |
| Download | skip if the file exists and its checksum matches |
| Create user/db/resource | check existence first |
A second run must print "nothing to do" and change nothing.

## Input handling
- Required arguments: `: "${VAR:?VAR is required}"`.
- Defaults: `${VAR:-default}`.
- Numeric validation: `[[ $n =~ ^[0-9]+$ ]] || die "not a number: $n"`.
- Never pass user-supplied text to `eval`, `sh -c`, or an unquoted command position. Build `cmd=(prog --flag "$value")` and run `"${cmd[@]}"`.
- Secrets come from the environment or a file with mode 600, never from arguments (visible in `ps`) or from the script body. Do not `set -x` around secrets.

## Exit codes and output
| Code | Meaning |
|---|---|
| 0 | success |
| 1 | runtime failure |
| 2 | usage error (bad flags, missing arguments) |
| 126, 127 | not executable, not found (set by the shell) |
| 130 | interrupted (Ctrl-C) |
Data goes to stdout, logs and errors to stderr, so the script can be used in pipelines.

## Debugging
- `bash -x script.sh` traces commands; `PS4='+ ${BASH_SOURCE}:${LINENO}: ' bash -x script.sh` adds locations.
- `set -E; trap 'echo "failed at line $LINENO" >&2' ERR` reports where `-e` stopped the script.
- `bash -n` checks syntax only; `shellcheck` finds quoting and logic errors. Use both.
