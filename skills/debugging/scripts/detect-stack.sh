#!/usr/bin/env bash
# Detect project stack, package manager, and likely test/lint/build commands.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: detect-stack.sh [dir]"
  echo "Prints stack, package manager, runtime versions and likely run/test/lint/build commands. Read-only."
  exit 0
fi
dir="${1:-.}"
cd "$dir"
has() { [ -e "$1" ]; }
echo "dir: $(pwd)"
if has package.json; then
  pm=npm
  has pnpm-lock.yaml && pm=pnpm
  has yarn.lock && pm=yarn
  has bun.lockb && pm=bun
  echo "stack: node  package-manager: $pm"
  command -v node >/dev/null 2>&1 && echo "node: $(node -v)"
  has .nvmrc && echo ".nvmrc: $(head -1 .nvmrc)"
  python3 - <<'PY'
import json
d = json.load(open("package.json"))
s = d.get("scripts", {})
for k in ("dev", "start", "test", "lint", "typecheck", "build"):
    if k in s:
        print("script %s: %s" % (k, s[k]))
if "engines" in d:
    print("engines:", d["engines"])
PY
fi
if has composer.json; then
  echo "stack: php  package-manager: composer"
  command -v php >/dev/null 2>&1 && echo "php: $(php -v | head -1)"
  python3 -c 'import json;d=json.load(open("composer.json"));print("composer scripts:",list(d.get("scripts",{}).keys()))'
  has artisan && echo "framework: laravel (php artisan test)"
  has vendor/bin/phpunit && echo "test: vendor/bin/phpunit"
  has vendor/bin/pest && echo "test: vendor/bin/pest"
fi
if has pyproject.toml || has requirements.txt || has setup.py; then
  pm=pip
  has poetry.lock && pm=poetry
  has uv.lock && pm=uv
  has Pipfile && pm=pipenv
  echo "stack: python  package-manager: $pm"
  command -v python3 >/dev/null 2>&1 && echo "python: $(python3 -V)"
  echo "test: pytest (or python -m unittest)"
fi
if has go.mod; then
  echo "stack: go"; echo "module/version: $(head -3 go.mod | tr '\n' ' ')"
  echo "test: go test ./...  vet: go vet ./..."
fi
if has Cargo.toml; then
  echo "stack: rust"; echo "test: cargo test  lint: cargo clippy  build: cargo build"
fi
if ls ./*.csproj ./*.sln >/dev/null 2>&1; then
  echo "stack: dotnet"; echo "test: dotnet test  build: dotnet build"
fi
has Makefile && { echo "Makefile targets:"; grep -E '^[a-zA-Z0-9_-]+:' Makefile | cut -d: -f1 | head -15 | tr '\n' ' '; echo; }
has docker-compose.yml || has compose.yaml && echo "docker compose present"
exit 0
