#!/usr/bin/env bash
# List route definitions in the current project (or given dir) for common frameworks.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: find-routes.sh [dir] [filter-regex]"
  echo "Prints file:line of route definitions (Express/Fastify/Koa, NestJS, Laravel, Django/Flask/FastAPI, Go, Rails, Spring, ASP.NET)."
  echo "Optional filter-regex narrows output, e.g. 'orders'."
  exit 0
fi
dir="${1:-.}"
filter="${2:-.}"
pat='(router|app|server|fastify|api)\.(get|post|put|patch|delete|all|use)\(|@(Get|Post|Put|Patch|Delete|Controller|RequestMapping|GetMapping|PostMapping|PutMapping|DeleteMapping|PatchMapping)\b|Route::(get|post|put|patch|delete|resource|apiResource)|\bpath\(|\bre_path\(|@(app|router|bp|blueprint)\.(route|get|post|put|patch|delete)|\.(HandleFunc|Handle|GET|POST|PUT|PATCH|DELETE)\(|^\s*(get|post|put|patch|delete|resources|namespace) [:"'"'"'/]|\[Http(Get|Post|Put|Patch|Delete)'
grep -rnE --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=vendor --exclude-dir=dist --exclude-dir=build --exclude-dir=__pycache__ --exclude-dir=.venv \
  --include='*.js' --include='*.ts' --include='*.mjs' --include='*.php' --include='*.py' --include='*.go' --include='*.rb' --include='*.java' --include='*.kt' --include='*.cs' --include='*.rs' \
  -e "$pat" "$dir" 2>/dev/null | grep -E -e "$filter" | head -200 || true
