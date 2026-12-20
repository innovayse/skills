#!/usr/bin/env bash
# Detect the project's stack and print lint / typecheck / build / test commands.
set -euo pipefail
usage() { cat <<'U'
Usage: detect-checks.sh [dir]
Prints detected stacks and the commands to run for lint, typecheck, build and test.
Read-only. Does not execute any of the commands.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
dir="${1:-.}"
cd "$dir"
found=0
say() { printf '%-10s %s\n' "$1" "$2"; }

if [ -f package.json ]; then
  found=1
  pm=npm
  [ -f pnpm-lock.yaml ] && pm=pnpm
  [ -f yarn.lock ] && pm=yarn
  { [ -f bun.lockb ] || [ -f bun.lock ]; } && pm=bun
  echo "[node] package manager: $pm"
  scripts=$(python3 -I - <<'PY'
import json
try:
    s = json.load(open("package.json")).get("scripts", {})
except Exception:
    s = {}
for k in ("lint","typecheck","type-check","tsc","build","test","test:unit","check","format:check"):
    if k in s:
        print(k)
PY
)
  if [ -z "$scripts" ]; then echo "  (no standard scripts in package.json)"; fi
  for k in $scripts; do
    if [ "$pm" = npm ] && [ "$k" != test ]; then say "  $k" "npm run $k"; else say "  $k" "$pm run $k"; fi
  done
  [ -f tsconfig.json ] && say "  tsc" "npx tsc --noEmit"
fi
if [ -f composer.json ]; then
  found=1; echo "[php] composer"
  [ -x vendor/bin/phpunit ] && say "  test" "vendor/bin/phpunit"
  [ -x vendor/bin/pest ] && say "  test" "vendor/bin/pest"
  [ -f artisan ] && say "  test" "php artisan test"
  [ -x vendor/bin/phpstan ] && say "  static" "vendor/bin/phpstan analyse"
  [ -x vendor/bin/pint ] && say "  lint" "vendor/bin/pint --test"
  [ -x vendor/bin/phpcs ] && say "  lint" "vendor/bin/phpcs"
fi
if [ -f pyproject.toml ] || [ -f requirements.txt ] || [ -f setup.py ] || [ -f pytest.ini ]; then
  found=1; echo "[python]"
  runner=""
  [ -f poetry.lock ] && runner="poetry run "
  [ -f uv.lock ] && runner="uv run "
  say "  test" "${runner}pytest"
  grep -qs "ruff" pyproject.toml 2>/dev/null && say "  lint" "${runner}ruff check ."
  grep -qs "mypy" pyproject.toml setup.cfg mypy.ini 2>/dev/null && say "  typecheck" "${runner}mypy ."
  grep -qs "flake8" pyproject.toml setup.cfg tox.ini .flake8 2>/dev/null && say "  lint" "${runner}flake8"
fi
if [ -f go.mod ]; then
  found=1; echo "[go]"
  say "  build" "go build ./..."; say "  static" "go vet ./..."; say "  test" "go test ./..."
fi
if [ -f Cargo.toml ]; then
  found=1; echo "[rust]"
  say "  build" "cargo build"; say "  lint" "cargo clippy --all-targets"; say "  test" "cargo test"
fi
if ls ./*.sln ./*.csproj >/dev/null 2>&1; then
  found=1; echo "[dotnet]"
  say "  build" "dotnet build"; say "  test" "dotnet test"
fi
if [ -f pom.xml ]; then found=1; echo "[java] maven"; say "  test" "mvn -q test"; fi
if [ -f build.gradle ] || [ -f build.gradle.kts ]; then found=1; echo "[java] gradle"; say "  test" "./gradlew test"; fi
if [ -f Makefile ]; then
  t=$(grep -E '^(lint|test|check|build|typecheck):' Makefile | cut -d: -f1 | tr '\n' ' ' || true)
  [ -n "$t" ] && { found=1; echo "[make] targets: $t"; }
fi
[ "$found" -eq 0 ] && echo "No known stack detected in $(pwd)."
exit 0
