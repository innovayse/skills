#!/usr/bin/env bash
# Detect the package manager(s) and print the exact commands to use. Read-only.
set -euo pipefail

usage() {
  cat <<'U'
Usage: dep-status.sh [project_dir] [--run]
Detects package managers from lockfiles, prints install/outdated/audit/test commands,
runtime constraints, and warns on mixed lockfiles. With --run, also executes the
read-only "outdated" command for each detected manager (no installs, no changes).
U
}
run=0; dir="."
for a in "$@"; do
  case "$a" in -h|--help) usage; exit 0;; --run) run=1;; *) dir="$a";; esac
done
cd "$dir"
echo "Project: $(pwd)"
if git rev-parse --git-dir >/dev/null 2>&1; then
  n=$(git status --short | wc -l | tr -d ' ')
  echo "Git: branch $(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?'), $n uncommitted change(s)"
fi

js=()
[ -f package-lock.json ] && js+=(npm)
[ -f pnpm-lock.yaml ] && js+=(pnpm)
[ -f yarn.lock ] && js+=(yarn)
{ [ -f bun.lockb ] || [ -f bun.lock ]; } && js+=(bun)
if [ "${#js[@]}" -gt 1 ]; then echo "WARN: multiple JS lockfiles (${js[*]}); keep one manager"; fi
if [ -f package.json ] && [ "${#js[@]}" -eq 0 ]; then echo "WARN: package.json without lockfile; ask which manager to use"; fi

declare -a cmds=()
show() { # name install outdated audit
  echo "== $1"
  echo "  install (clean): $2"
  echo "  outdated:        $3"
  echo "  audit:           $4"
  cmds+=("$3")
}
for m in ${js[@]+"${js[@]}"}; do
  case "$m" in
    npm)  show npm  "npm ci" "npm outdated" "npm audit";;
    pnpm) show pnpm "pnpm install --frozen-lockfile" "pnpm outdated" "pnpm audit";;
    yarn) if grep -q 'yarn lockfile v1' yarn.lock 2>/dev/null; then
            show yarn "yarn install --frozen-lockfile" "yarn outdated" "yarn audit"
          else show yarn "yarn install --immutable" "yarn upgrade-interactive (berry: yarn outdated via plugin)" "yarn npm audit"; fi;;
    bun)  show bun  "bun install --frozen-lockfile" "bun outdated" "bun audit";;
  esac
done
[ -f composer.lock ] && show composer "composer install" "composer outdated --direct" "composer audit"
if [ -f poetry.lock ]; then show poetry "poetry install" "poetry show --outdated" "pip-audit (export first: poetry export | pip-audit -r /dev/stdin)"
elif [ -f uv.lock ]; then show uv "uv sync --frozen" "uv pip list --outdated" "pip-audit"
elif ls requirements*.txt >/dev/null 2>&1; then show pip "pip install -r requirements.txt" "pip list --outdated" "pip-audit -r requirements.txt"; fi
[ -f go.sum ] && show go "go build ./..." "go list -u -m all" "govulncheck ./..."
[ -f Cargo.lock ] && show cargo "cargo build --locked" "cargo outdated" "cargo audit"
[ -f Gemfile.lock ] && show bundler "bundle install" "bundle outdated" "bundle audit"
ls ./*.csproj ./*.sln >/dev/null 2>&1 && show dotnet "dotnet restore" "dotnet list package --outdated" "dotnet list package --vulnerable"

echo "== Runtime constraints"
[ -f .nvmrc ] && echo "  .nvmrc: $(cat .nvmrc)"
[ -f .node-version ] && echo "  .node-version: $(cat .node-version)"
[ -f package.json ] && grep -E '"(node|npm)"\s*:' package.json | head -2 | sed 's/^/  engines: /' || true
[ -f composer.json ] && grep -E '"php"\s*:' composer.json | head -1 | sed 's/^/  composer: /' || true
[ -f .python-version ] && echo "  .python-version: $(cat .python-version)"
[ -f pyproject.toml ] && grep -E 'requires-python|python *=' pyproject.toml | head -2 | sed 's/^/  pyproject: /' || true
[ -f go.mod ] && grep -E '^go ' go.mod | sed 's/^/  go.mod: /' || true
[ -d .github/workflows ] && grep -rhE 'node-version|php-version|python-version|go-version' .github/workflows 2>/dev/null | sort -u | head -5 | sed 's/^/  CI: /' || true

echo "== Test/build scripts"
[ -f package.json ] && grep -E '"(build|test|lint|typecheck|type-check)"\s*:' package.json | sed 's/^/  /' || true
[ -f composer.json ] && grep -E '"(test|lint|analyse|stan)"\s*:' composer.json | sed 's/^/  /' || true

if [ "$run" -eq 1 ]; then
  echo "== Running read-only outdated commands"
  for c in ${cmds[@]+"${cmds[@]}"}; do
    case "$c" in *"("*) continue;; esac
    echo "\$ $c"; (eval "$c" 2>&1 | head -40) || true
  done
fi
