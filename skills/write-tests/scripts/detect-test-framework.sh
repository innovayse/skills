#!/usr/bin/env bash
# Detect test framework, run commands, test directories, naming pattern and sample test files.
set -euo pipefail
usage() { cat <<'U'
Usage: detect-test-framework.sh [dir]
Prints: framework(s), command to run all tests, command for one file, coverage command,
test directories, naming pattern, and 2 existing test files to copy conventions from.
Read-only. Does not run any tests.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
cd "${1:-.}"
SKIP='node_modules|vendor|\.git|dist|build|\.venv|venv|target|\.next'
found=0
out() { printf '%-12s %s\n' "$1" "$2"; }
dep() { grep -qs "\"$1\"" package.json; }

if [ -f package.json ]; then
  found=1; pm=npm; [ -f pnpm-lock.yaml ] && pm=pnpm; [ -f yarn.lock ] && pm=yarn
  echo "[node] package manager: $pm"
  for fw in vitest jest mocha "@playwright/test" cypress ava; do
    if dep "$fw"; then
      case $fw in
        vitest) out framework vitest; out one-file "npx vitest run <file>"; out coverage "npx vitest run --coverage";;
        jest) out framework jest; out one-file "npx jest <file>"; out coverage "npx jest --coverage";;
        mocha) out framework mocha; out one-file "npx mocha <file>";;
        "@playwright/test") out framework playwright; out one-file "npx playwright test <file>";;
        cypress) out framework cypress; out one-file "npx cypress run --spec <file>";;
        ava) out framework ava; out one-file "npx ava <file>";;
      esac
    fi
  done
  t=$(python3 -I -c 'import json;print(json.load(open("package.json")).get("scripts",{}).get("test",""))' 2>/dev/null || true)
  [ -n "$t" ] && out run-all "$pm run test   (script: $t)"
fi
if [ -f composer.json ]; then
  found=1; echo "[php]"
  if [ -x vendor/bin/pest ]; then out framework pest; out run-all "vendor/bin/pest"; out one-file "vendor/bin/pest <file>"; out coverage "vendor/bin/pest --coverage"
  elif [ -f artisan ]; then out framework "phpunit (laravel)"; out run-all "php artisan test"; out one-file "php artisan test <file>"
  else out framework phpunit; out run-all "vendor/bin/phpunit"; out one-file "vendor/bin/phpunit <file>"; out coverage "vendor/bin/phpunit --coverage-text"; fi
fi
if [ -f pyproject.toml ] || [ -f pytest.ini ] || [ -f setup.cfg ] || [ -f requirements.txt ]; then
  found=1; echo "[python]"; r=""; [ -f poetry.lock ] && r="poetry run "; [ -f uv.lock ] && r="uv run "
  if grep -qsE "pytest" pyproject.toml pytest.ini setup.cfg requirements*.txt tox.ini 2>/dev/null || ls conftest.py tests/conftest.py >/dev/null 2>&1; then
    out framework pytest; out run-all "${r}pytest"; out one-file "${r}pytest <file>::<test_name>"; out coverage "${r}pytest --cov=<pkg> --cov-report=term-missing"
  else out framework unittest; out run-all "${r}python -m unittest discover"; fi
fi
if [ -f go.mod ]; then found=1; echo "[go]"; out framework "go test"; out run-all "go test ./..."; out one-file "go test ./<pkg> -run <TestName>"; out coverage "go test ./... -cover"; fi
if [ -f Cargo.toml ]; then found=1; echo "[rust]"; out framework "cargo test"; out run-all "cargo test"; out one-file "cargo test <name>"; fi
if ls ./*.sln ./*.csproj >/dev/null 2>&1; then found=1; echo "[dotnet]"; out run-all "dotnet test"; out one-file "dotnet test --filter <Name>"; fi
[ -f pom.xml ] && { found=1; echo "[java] maven"; out run-all "mvn -q test"; out one-file "mvn -q test -Dtest=<Class>"; }
{ [ -f build.gradle ] || [ -f build.gradle.kts ]; } && { found=1; echo "[java] gradle"; out run-all "./gradlew test"; out one-file "./gradlew test --tests <Class>"; }
[ "$found" -eq 0 ] && { echo "No known stack detected in $(pwd)."; exit 0; }

echo "== Test directories"
find . -maxdepth 4 -type d \( -name tests -o -name test -o -name __tests__ -o -name spec -o -name e2e \) 2>/dev/null | grep -Ev "/($SKIP)(/|$)" | head -10
echo "== Naming pattern (counts)"
tf=$(find . -type f \( -name '*.test.*' -o -name '*.spec.*' -o -name 'test_*.py' -o -name '*_test.py' -o -name '*_test.go' -o -name '*Test.php' -o -name '*Test.java' -o -name '*Tests.cs' -o -name '*.test.rs' \) 2>/dev/null | grep -Ev "/($SKIP)/" || true)
for p in '\.test\.' '\.spec\.' '/test_[^/]*\.py$' '_test\.py$' '_test\.go$' 'Test\.php$' 'Test\.java$' 'Tests\.cs$'; do
  c=$(printf '%s\n' "$tf" | grep -cE "$p" || true); [ "${c:-0}" -gt 0 ] && out "$p" "$c files"
done
echo "== Sample tests (read these for style)"
printf '%s\n' "$tf" | sed '/^$/d' | head -2
[ -z "$tf" ] && echo "(no test files found; ask before choosing a framework)"
exit 0
