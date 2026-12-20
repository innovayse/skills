# Portability: macOS (BSD) and Linux (GNU)

Open this file at Procedure step 11, whenever a script must run on both platforms, or when a command behaves differently than expected.

## Shell versions
- macOS ships bash 3.2 at `/bin/bash` (and zsh as the login shell). Bash 4+ features are absent there: associative arrays (`declare -A`), `mapfile`/`readarray`, `${var,,}` and `${var^^}`, `&>>`, `|&`, negative array indices, `coproc`, `wait -n`.
- Decide the target up front. If bash 3.2 must work, avoid the list above and test with `/bin/bash script.sh`.
- `#!/usr/bin/env bash` picks the first bash in PATH (may be 5.x from Homebrew). To enforce a minimum: `((BASH_VERSINFO[0] >= 4)) || { echo "bash 4+ required" >&2; exit 1; }`.
- zsh differences when a user sources instead of runs: arrays are 1-indexed, unquoted `$var` does not word-split, `$0` inside functions differs. Write scripts for bash and run them, do not `source` them.
- `#!/bin/sh` means POSIX only (dash on Debian/Ubuntu). No `[[ ]]`, arrays, `local` is common but not POSIX, no `${var//a/b}`, no `<<<`, no `source` (use `.`), no `function name {`, no `==` in `[ ]` (use `=`), no `echo -e`.

## Command differences
| Need | GNU (Linux) | BSD (macOS) | Portable approach |
|---|---|---|---|
| In-place edit | `sed -i 's/a/b/' f` | `sed -i '' 's/a/b/' f` | `sed 's/a/b/' f > "$tmp" && mv "$tmp" f` |
| Extended regex in sed | `sed -E` or `-r` | `sed -E` | use `-E` only |
| Resolve symlinks | `readlink -f p` | not on older macOS | `cd "$(dirname p)" && pwd -P`, or python3 `os.path.realpath` |
| Parse a date | `date -d "2026-01-02"` | `date -j -f "%Y-%m-%d" "2026-01-02" +%s` | branch on `uname -s`, or `python3 -c` |
| Epoch to date | `date -d @N` | `date -r N` | branch on `uname -s` |
| File mtime | `stat -c %Y f` | `stat -f %m f` | branch on `uname -s`, or `find f -newer other` |
| File size | `stat -c %s f` | `stat -f %z f` | `wc -c < f` |
| Perl regex | `grep -P` | absent | `grep -E`, or `perl -ne` |
| Skip empty xargs | `xargs -r` | default behavior differs | `find ... -print0 \| xargs -0 cmd` with a guard, or a `while read` loop |
| Null-delimited sort | `sort -z` | present on recent macOS only | avoid; use `find -print0` loops |
| Temp file | `mktemp /tmp/x.XXXXXX` | same, but `mktemp -t x` differs | always pass a full template with trailing X characters |
| Copy preserving | `cp -a` | `cp -a` on recent macOS; older: `cp -R -p` | `cp -Rp` |
| Case conversion | `${v,,}` (bash 4) | bash 3.2 lacks it | `printf '%s' "$v" \| tr '[:upper:]' '[:lower:]'` |
| Reverse lines | `tac` | absent (`tail -r`) | `awk '{a[NR]=$0} END{for(i=NR;i>0;i--)print a[i]}'` |
| Real time zone data | same | same | set `TZ=UTC` for deterministic output |
| Echo escapes | `echo -e` | prints `-e` literally in some shells | `printf` |
| Open a file or URL | `xdg-open` | `open` | detect with `command -v` |
| Clipboard | `xclip`, `wl-copy` | `pbcopy` | detect with `command -v` |
| CPU count | `nproc` | `sysctl -n hw.ncpu` | `getconf _NPROCESSORS_ONLN` |
| Hash | `sha256sum`, `md5sum` | `shasum -a 256`, `md5` | `shasum -a 256` exists on both when perl is present; else detect |

## Detecting the platform
```
case "$(uname -s)" in
  Darwin) OS=macos ;;
  Linux)  OS=linux ;;
  *)      echo "unsupported OS: $(uname -s)" >&2; exit 1 ;;
esac
```
Prefer feature detection for single flags: `if sed --version >/dev/null 2>&1; then SED_INPLACE=(-i); else SED_INPLACE=(-i ''); fi`, then `sed "${SED_INPLACE[@]}" 's/a/b/' file`.

## Tools that may be missing
Do not assume: `jq`, `shellcheck`, `gsed`, `gdate`, `realpath` (macOS 13+ has it), `timeout` (macOS lacks it; `gtimeout` from coreutils), `flock` (absent on macOS; use `mkdir` as a lock), `ts`, `tree`. Check with `command -v` at the top and print an install hint per platform.

## Locale and encoding
Set `LC_ALL=C` for byte-wise `sort`, `grep` ranges, and `tr` on arbitrary data. Leave it unset for user-facing text. `sort` order differs by locale; set `LC_ALL=C` whenever the output is compared or committed.

## Line endings and shebangs
- Scripts must use LF. A CRLF shebang fails with `bad interpreter`. Check with `file script.sh` or `grep -c $'\r' script.sh`.
- Do not rely on the executable bit surviving a zip; document `chmod +x` or run via `bash script.sh`.
