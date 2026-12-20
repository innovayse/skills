#!/usr/bin/env bash
# Print a factual overview of a project: manifests, entry points, directory map, languages, env var names.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: project-overview.sh [dir]"
  echo "Prints manifests, scripts, likely entry points, top-level layout, file counts by extension,"
  echo "and environment variable NAMES referenced in code (never values). Read-only."
  exit 0
fi
cd "${1:-.}"
excl='node_modules|vendor|dist|build|\.git|\.next|target|__pycache__|\.venv'
echo "== dir: $(pwd)"
echo "== top level"
ls -1 | head -40
echo "== docs"
ls -1 README* CONTRIBUTING* SONIK.md AGENTS.md docs 2>/dev/null | head -10 || true
echo "== manifests"
for f in package.json composer.json pyproject.toml requirements.txt go.mod Cargo.toml pom.xml build.gradle Gemfile Makefile Dockerfile docker-compose.yml compose.yaml; do
  [ -e "$f" ] && echo "$f"
done
if [ -f package.json ]; then
  python3 - <<'PY'
import json
d = json.load(open("package.json"))
for k in ("name", "version", "main", "module", "bin", "type"):
    if k in d:
        print("package.%s: %s" % (k, d[k]))
for k, v in d.get("scripts", {}).items():
    print("script %s: %s" % (k, v))
PY
fi
echo "== likely entry points"
for f in src/index.ts src/index.js src/main.ts src/main.js src/app.ts src/app.js index.js server.js app.js main.py app.py manage.py src/main.rs src/lib.rs main.go artisan public/index.php bootstrap/app.php routes/web.php routes/api.php; do
  [ -e "$f" ] && echo "$f"
done
find . -maxdepth 3 -path ./node_modules -prune -o -path ./vendor -prune -o -type f \( -path './cmd/*/main.go' -o -name 'Program.cs' \) -print 2>/dev/null | head -5
echo "== file counts by extension"
find . -type f 2>/dev/null | grep -vE "/($excl)/" | sed -n 's/.*\.\([A-Za-z0-9]\{1,6\}\)$/\1/p' | sort | uniq -c | sort -rn | head -10
echo "== env var names referenced (names only)"
grep -rIhoE "(process\.env\.[A-Z_][A-Z0-9_]*|getenv\(['\"][A-Z_][A-Z0-9_]*|env\(['\"][A-Z_][A-Z0-9_]*|os\.environ(\.get)?[\[(]['\"][A-Z_][A-Z0-9_]*|os\.Getenv\(\"[A-Z_][A-Z0-9_]*)" . \
  --exclude-dir=node_modules --exclude-dir=vendor --exclude-dir=.git --exclude-dir=dist --exclude-dir=build --exclude-dir=target --exclude-dir=.venv 2>/dev/null \
  | sed -E "s/.*[.(\[]['\"]?([A-Z_][A-Z0-9_]*)$/\1/" | sort -u | head -40
exit 0
