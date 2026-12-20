#!/usr/bin/env bash
# Find SQL built by string concatenation/interpolation in application code (injection candidates).
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  cat <<U
Usage: find-sql-concat.sh [path ...]
Defaults to files changed vs HEAD in a git repo, else '.'.
Flags lines where a SQL keyword statement is combined with +, ., f-string, template literal \${}, %s formatting or fmt.Sprintf.
Heuristic, read-only. Exit 1 if candidates found, 0 otherwise.
U
  exit 0
fi
targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    while IFS= read -r f; do [ -f "$f" ] && targets+=("$f"); done < <(git diff --name-only HEAD 2>/dev/null)
  fi
  [ ${#targets[@]} -eq 0 ] && targets=(.)
fi
kw='(SELECT .* FROM|INSERT INTO|UPDATE [A-Za-z_`"]+ SET|DELETE FROM|WHERE )'
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
grep -rniE --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor --exclude-dir=dist --exclude-dir=build --exclude-dir=__pycache__ --exclude-dir=.venv \
  --include='*.js' --include='*.ts' --include='*.tsx' --include='*.mjs' --include='*.py' --include='*.php' --include='*.go' --include='*.rb' --include='*.java' --include='*.kt' --include='*.cs' --include='*.rs' \
  -e "$kw" "${targets[@]}" 2>/dev/null \
  | grep -E '(\$\{[^}]+\}|f"[^"]*\{|f'"'"'[^'"'"']*\{|" *\+ *[A-Za-z_]|'"'"' *\+ *[A-Za-z_]|\. *\$[A-Za-z_]|%s|%d|\$[a-zA-Z_]+ *["'"'"']|fmt\.Sprintf|\.format\()' \
  | grep -vE '(\$[0-9]+|\?|:[a-z_]+)\s*[,)]?\s*$' > "$tmp" || true
if [ -s "$tmp" ]; then cat "$tmp"; echo "--- candidates above: replace with bind parameters (\$1, ?, :name)"; exit 1; fi
echo "no concatenated SQL found"
