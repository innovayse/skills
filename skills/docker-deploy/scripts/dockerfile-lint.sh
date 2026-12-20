#!/usr/bin/env bash
# Static checks for Dockerfiles, .dockerignore and compose files. Read-only; does not need docker.
set -euo pipefail

usage() {
  cat <<'U'
Usage: dockerfile-lint.sh [project_dir]
Checks: unpinned/latest base images, missing USER, shell-form CMD, secrets in ENV/ARG,
COPY . before dependency install, missing HEALTHCHECK, missing .dockerignore entries,
compose without healthchecks or with public DB ports. Exit 1 if any FAIL.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
cd "${1:-.}"
fail=0
warn() { echo "  WARN: $*"; }
bad()  { echo "  FAIL: $*"; fail=1; }

files=$(ls Dockerfile Dockerfile.* *.Dockerfile 2>/dev/null || true)
[ -z "$files" ] && echo "No Dockerfile found in $(pwd)"
for f in $files; do
  echo "== $f"
  grep -qiE '^FROM ' "$f" || bad "no FROM"
  while IFS= read -r line; do
    img=$(echo "$line" | awk '{print $2}')
    case "$img" in
      *:latest) bad "base image uses latest: $img";;
      *@sha256:*) ;;
      *:*) ;;
      scratch|*'$'*|'') ;;
      *) bad "base image has no tag: $img";;
    esac
  done < <(grep -iE '^FROM ' "$f" | grep -viE ' AS [a-z0-9_-]+$' ; grep -iE '^FROM .* AS ' "$f" | sed -E 's/ [Aa][Ss] .*//')
  n_from=$(grep -ciE '^FROM ' "$f" || true)
  [ "$n_from" -lt 2 ] && warn "single stage; consider multi-stage to drop build tools"
  grep -qE '^USER ' "$f" || bad "no USER instruction (runs as root)"
  grep -qE '^USER (root|0)\s*$' "$f" && warn "USER root present; make sure final stage is non-root"
  grep -qE '^HEALTHCHECK ' "$f" || warn "no HEALTHCHECK (ok if compose/orchestrator defines one)"
  if grep -E '^CMD |^ENTRYPOINT ' "$f" | grep -vE '\[' >/dev/null; then bad "shell-form CMD/ENTRYPOINT; use exec form [\"a\",\"b\"]"; fi
  grep -qiE '^(ENV|ARG) +[A-Za-z_]*(PASSWORD|SECRET|TOKEN|API_?KEY|PRIVATE)[A-Za-z_]*(=| )' "$f" && bad "secret-looking ENV/ARG (visible in image history)"
  grep -qE '^COPY +\.env( |$)|^COPY +.*\.env ' "$f" && bad "COPY of .env file"
  grep -qE 'apt-get install' "$f" && ! grep -qE 'no-install-recommends' "$f" && warn "apt-get install without --no-install-recommends"
  grep -qE 'apt-get install' "$f" && ! grep -qE 'rm -rf /var/lib/apt/lists' "$f" && warn "apt lists not cleaned in same layer"
  grep -qE 'npm install( |$)' "$f" && warn "npm install; prefer npm ci for reproducible builds"
  # cache order: first 'COPY . ' must come after an install step
  first_copy=$(grep -nE '^COPY +(\./)? *\. ' "$f" | head -1 | cut -d: -f1 || true)
  first_inst=$(grep -nE 'npm ci|npm install|pnpm install|yarn install|composer install|pip install|go mod download|cargo (fetch|build)|bundle install' "$f" | head -1 | cut -d: -f1 || true)
  if [ -n "$first_copy" ] && { [ -z "$first_inst" ] || [ "$first_copy" -lt "$first_inst" ]; }; then
    warn "COPY . appears before dependency install (line $first_copy); copy manifests first for layer cache"
  fi
done

echo "== .dockerignore"
if [ -f .dockerignore ]; then
  for need in .git node_modules '.env'; do
    grep -qE "^${need}" .dockerignore || warn "missing entry: $need"
  done
else
  [ -n "$files" ] && bad "no .dockerignore"
fi

for c in docker-compose.yml docker-compose.yaml compose.yml compose.yaml; do
  [ -f "$c" ] || continue
  echo "== $c"
  grep -q 'healthcheck:' "$c" || warn "no healthcheck defined"
  grep -qE 'image:.*(:latest|^[^:]*$)' "$c" && grep -E 'image:' "$c" | grep -qE ':latest' && bad "image uses :latest"
  grep -qE '^\s*-\s*"?(0\.0\.0\.0:)?(3306|5432|6379|27017|9200):' "$c" && bad "database/cache port published on all interfaces; bind 127.0.0.1:port:port"
  grep -qE 'restart:' "$c" || warn "no restart policy"
  grep -qE '(PASSWORD|SECRET|TOKEN)[A-Z_]*: *[^$ ][^ ]*$' "$c" && warn "literal secret value in compose; use env_file or \${VAR}"
done
[ "$fail" -eq 0 ] && echo "Result: OK (warnings are advisory)" || echo "Result: FAIL"
exit "$fail"
