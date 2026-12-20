---
name: logging-monitoring
description: Add structured logging, request tracing, metrics, health checks and alerts to an application. Use when asked to add logs, make logs useful, add a /health endpoint, metrics, Sentry, tracing or alerting. Not for fixing a specific bug (debugging) or try/catch design (error-handling).
---

# Logging and Monitoring

The app emits structured, leveled, secret-free logs with correlation ids, exposes health and key metrics, and has alerts for failures.

## Inputs to collect
0. Run `scripts/logging-audit.sh .` from the project root. It lists detected logger and monitoring libraries, counts debug-style output per file, and shows existing health and request-id code. Use it instead of the manual greps below when it covers them.
1. Detect the stack: `ls package.json composer.json pyproject.toml go.mod Cargo.toml 2>/dev/null`; read the dependency file for existing loggers (pino, winston, monolog, structlog, loguru, slog, zap, tracing) and monitoring (Sentry, Prometheus, OpenTelemetry, Datadog).
2. Find current logging: `grep -rnE "console\.(log|error|warn)|print\(|var_dump|error_log|fmt\.Print|println!" <src> | head -50`.
3. Find the entry points: HTTP server setup, middleware chain, job/worker runners.
4. Read the deploy config (`Dockerfile`, compose, CI) to see where logs go (stdout, file, collector).
5. Ask the user only if the monitoring backend (Sentry, Prometheus, a hosted APM) is unspecified and no existing tool is found.

## Procedure
1. For per-stack setup code (pino, winston, monolog, structlog, slog, tracing, serilog) read `references/logger-setup.md`. Reuse the logger already in the project. If none → add the idiomatic one for the stack (pino, monolog, structlog, slog) as a single shared module.
2. Configure it once: JSON output in production, readable output in dev, level from `LOG_LEVEL` (default `info`), write to stdout/stderr.
3. Define level use: `error` = operation failed and needs attention; `warn` = recoverable or degraded; `info` = business events and lifecycle; `debug` = diagnostics, off in production.
4. Add request-id middleware: take `X-Request-Id` from the request or generate one, attach it to a request-scoped logger, return it in the response header.
5. Log structured fields, not interpolated strings: `logger.info({ orderId, userId, durationMs }, "order created")`.
6. Add an access log line per request: method, route template (not raw URL), status, duration, request id.
7. Log errors with message, stack, request id and relevant ids at the catch boundary once; do not log and rethrow at every layer.
8. Redact sensitive fields in logger config: `password`, `token`, `authorization`, `cookie`, `secret`, card and personal data.
9. Replace `console.log`/`print` debugging output with leveled logger calls or delete it.
10. For endpoint contracts, metric and label tables, error-tracking settings and the alert starter set read `references/health-metrics-alerts.md`. Add `GET /health` (liveness: process up) and `GET /ready` (readiness: DB/cache reachable with a short timeout). Return 200 or 503 with a small JSON body.
11. Add metrics only for what you can alert on: request count, error rate, latency histogram, queue depth, job failures. Expose `/metrics` if Prometheus is in use.
12. Add error tracking (Sentry or the existing tool) initialized from an env var DSN; skip silently when the DSN is unset.
13. Define alerts as config or a list for the user: error rate above threshold, health check failing, latency p95 high, disk or queue growth.

## Verification
- Re-run `scripts/logging-audit.sh .`; debug-output count in touched files is 0 and the sensitive-words section is empty.
- Run the app; trigger a success and a failure request; confirm each emits one JSON line with the request id.
- `curl -i localhost:<port>/health` returns 200; stop the dependency and confirm `/ready` returns 503.
- Send a request containing a password/token; grep the log output for it → no match.
- Run the build, lint and type check; they pass.
- `grep -rnE "console\.log|print\(" <src>` shows no leftover debug output in files you touched.

## Output
```
Logging: <library, format, level control>
Added: <middleware, health endpoints, metrics, error tracking>
Redacted fields: <list>
Alerts proposed: <list with thresholds>
Verified: <commands and results>
Needs from you: <DSN, dashboard, alert channel, or "none">
```

## Rules
- NEVER log secrets, tokens, passwords, full card numbers or personal data.
- NEVER log inside hot loops at `info` or above.
- NEVER block requests on log or metric delivery; make it async or best effort.
- Use one logger instance across the app; no ad hoc loggers per file.
- Use route templates in metrics labels, never raw ids or URLs (cardinality).
- Do not claim monitoring works without having triggered a real event.

## Common mistakes
- Logging an error at every layer → log once where it is handled.
- String-concatenated messages → pass fields so they can be searched.
- Request ids not propagated to downstream calls and jobs → pass the header or context along.
- `/health` that checks the database and takes the app down when the DB blips → keep liveness shallow, put dependency checks in readiness.
- Metrics labeled by user id or full path → label by route template and status class.
- Debug level left on in production → default to `info`.
