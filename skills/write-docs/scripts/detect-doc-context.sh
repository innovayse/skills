#!/usr/bin/env bash
# Gather facts needed to write docs: existing docs, package manager, scripts, env vars, license, language.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: detect-doc-context.sh [dir]"
  echo "Prints existing doc files, detected package manager and its install/run commands,"
  echo "manifest scripts, .env.example variable NAMES, license, and doc comment style hints. Read-only."
  exit 0
fi
cd "${1:-.}"
echo "== dir: $(pwd)"
echo "== existing docs"
if git rev-parse --git-dir >/dev/null 2>&1; then
  git ls-files | grep -iE '(^|/)readme|(^|/)docs/|\.md$|\.mdx$|\.rst$' | head -40 || true
else
  find . -type f \( -iname 'readme*' -o -name '*.md' -o -name '*.rst' \) -not -path '*/node_modules/*' -not -path '*/vendor/*' | head -40
fi
echo "== package manager / commands"
if [ -f package.json ]; then
  pm=npm; run="npm run"; inst="npm install"
  [ -f package-lock.json ] && { inst="npm ci"; }
  [ -f pnpm-lock.yaml ] && { pm=pnpm; run="pnpm"; inst="pnpm install"; }
  [ -f yarn.lock ] && { pm=yarn; run="yarn"; inst="yarn install"; }
  [ -f bun.lockb ] && { pm=bun; run="bun run"; inst="bun install"; }
  echo "node: $pm  install: $inst  run: $run <script>"
  python3 - <<'PY'
import json
d = json.load(open("package.json"))
print("name:", d.get("name"), " version:", d.get("version"), " license:", d.get("license"))
print("description:", d.get("description"))
if "engines" in d: print("engines:", d["engines"])
for k, v in d.get("scripts", {}).items():
    print("script %s: %s" % (k, v))
PY
fi
if [ -f composer.json ]; then
  echo "php: composer  install: composer install"
  python3 -c 'import json;d=json.load(open("composer.json"));print("name:",d.get("name")," license:",d.get("license"));print("require:",d.get("require"));print("scripts:",list(d.get("scripts",{}).keys()))'
fi
if [ -f pyproject.toml ] || [ -f requirements.txt ]; then
  if [ -f poetry.lock ]; then echo "python: poetry  install: poetry install  run: poetry run <cmd>"
  elif [ -f uv.lock ]; then echo "python: uv  install: uv sync  run: uv run <cmd>"
  else echo "python: pip  install: pip install -r requirements.txt (or pip install -e .)"; fi
  [ -f pyproject.toml ] && grep -E '^(name|version|requires-python|license)' pyproject.toml | head -5 || true
fi
[ -f go.mod ] && { echo "go: install: go mod download  test: go test ./...  build: go build ./..."; head -3 go.mod; }
[ -f Cargo.toml ] && { echo "rust: build: cargo build  test: cargo test"; grep -E '^(name|version|license|edition)' Cargo.toml | head -5; }
echo "== env var names"
for f in .env.example .env.sample .env.dist; do
  if [ -f "$f" ]; then echo "from $f:"; grep -E '^[A-Za-z_][A-Za-z0-9_]*=' "$f" | cut -d= -f1; fi
done
echo "== license"
ls -1 LICENSE* COPYING* 2>/dev/null | head -3 || true
echo "== doc comment style hints"
ls ./*.ts ./src/*.ts >/dev/null 2>&1 && echo "typescript: use TSDoc/JSDoc"
ls ./*.php ./src/*.php ./app/*.php >/dev/null 2>&1 && echo "php: use PHPDoc"
ls ./*.py ./src/*.py >/dev/null 2>&1 && echo "python: use docstrings (match existing style: google, numpy or rest)"
ls ./*.go >/dev/null 2>&1 && echo "go: doc comments start with the symbol name"
exit 0
