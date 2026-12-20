#!/usr/bin/env bash
# Read-only audit of logging and monitoring state for a project.
set -euo pipefail

usage() {
  cat <<'U'
Usage: logging-audit.sh [project_dir]
Detects stack, existing logger and monitoring libs, counts debug-style output
(console.log, print, var_dump, fmt.Print, println!), and checks for health
endpoints and request-id handling. Read-only.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac

dir="${1:-.}"
cd "$dir"
echo "Project: $(pwd)"

echo "== Stack"
for f in package.json composer.json pyproject.toml requirements.txt go.mod Cargo.toml Gemfile pom.xml; do
  [ -f "$f" ] && echo "  found $f"
done

echo "== Known logging/monitoring libraries in manifests"
libs='pino|winston|bunyan|morgan|loglevel|@sentry|sentry-sdk|sentry/sentry|prom-client|prometheus|opentelemetry|dd-trace|datadog|monolog|structlog|loguru|slog|zap|zerolog|logrus|tracing|log4j|serilog|newrelic'
for f in package.json composer.json pyproject.toml requirements.txt go.mod Cargo.toml; do
  [ -f "$f" ] && grep -oiE "\"?($libs)[A-Za-z0-9_./@-]*" "$f" 2>/dev/null | sort -u | sed "s|^|  $f: |" || true
done

excl='--exclude-dir=node_modules --exclude-dir=vendor --exclude-dir=.git --exclude-dir=dist --exclude-dir=build --exclude-dir=.next --exclude-dir=__pycache__ --exclude-dir=.venv --exclude-dir=target'
inc='--include=*.js --include=*.jsx --include=*.ts --include=*.tsx --include=*.mjs --include=*.vue --include=*.py --include=*.php --include=*.go --include=*.rs --include=*.rb --include=*.java --include=*.cs'

echo "== Debug-style output (candidates to replace with the logger)"
# shellcheck disable=SC2086
hits=$(grep -rnE 'console\.(log|debug|info)\(|^\s*print\(|var_dump\(|dd\(|error_log\(|fmt\.Print|println!\(|System\.out\.print' $excl $inc . 2>/dev/null || true)
if [ -z "$hits" ]; then echo "  none"; else
  echo "$hits" | wc -l | tr -d ' ' | sed 's/^/  total: /'
  echo "  by file (top 15):"
  echo "$hits" | cut -d: -f1 | sort | uniq -c | sort -rn | head -15 | sed 's/^/    /'
fi

echo "== Health and readiness endpoints"
# shellcheck disable=SC2086
grep -rnE "['\"/](health|healthz|ready|readyz|livez|ping)['\"]" $excl $inc . 2>/dev/null | head -8 | sed 's/^/  /' || true

echo "== Request id handling"
# shellcheck disable=SC2086
grep -rniE 'x-request-id|request_id|requestId|correlation' $excl $inc . 2>/dev/null | head -5 | sed 's/^/  /' || true

echo "== Sensitive words near log calls (review manually)"
# shellcheck disable=SC2086
grep -rniE '(log|logger|console)[A-Za-z_.]*\(.*(password|passwd|token|secret|authorization|cookie|card)' $excl $inc . 2>/dev/null | head -10 | sed 's/^/  /' || true
echo "Done."
