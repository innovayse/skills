# Health checks, metrics, error tracking, alerts

Open this file at Procedure steps 10-13 of SKILL.md.

## Health endpoints
| Endpoint | Meaning | Checks | Failure code |
|---|---|---|---|
| `GET /health` (liveness) | process is running | none external; return immediately | none expected; restart if unreachable |
| `GET /ready` (readiness) | can serve traffic | DB `SELECT 1`, cache `PING`, each with 1-2 s timeout | 503 |

Response body (small, no secrets, no versions of internals):
```json
{"status":"ok","checks":{"db":"ok","cache":"ok"}}
```
503 body lists which check failed: `{"status":"degraded","checks":{"db":"fail"}}`.
Do not require auth on these; do not expose them on a public path if the platform supports an internal port. Docker `HEALTHCHECK` and orchestrator probes call `/health` for liveness and `/ready` for readiness.

## What to measure (only what you will alert on)
| Metric | Type | Labels | Alert use |
|---|---|---|---|
| `http_requests_total` | counter | method, route template, status class | error rate |
| `http_request_duration_seconds` | histogram | method, route template | p95 latency |
| `job_failures_total` | counter | job name | failing workers |
| `queue_depth` | gauge | queue | backlog growth |
| `db_pool_in_use` | gauge | none | pool exhaustion |

Label rules: route template (`/users/:id`), never the raw URL or an id; status class (`2xx`, `5xx`); no user, email or tenant ids. Unbounded labels exhaust metric storage.

Prometheus clients: Node `prom-client` (`collectDefaultMetrics()` + `/metrics`), Python `prometheus_client`, Go `promhttp.Handler()`, PHP `promphp/prometheus_client_php`, Laravel `spatie/laravel-prometheus`. Protect `/metrics` from the public internet.

## Error tracking
Initialize once at process start from `SENTRY_DSN` (or the existing tool); when unset, do nothing and log nothing. Set `environment` from `APP_ENV` and `release` from the git sha. Scrub: `beforeSend` removes request bodies, cookies, auth headers. Capture at the boundary that handles the error, not at every layer. Sample traces (`tracesSampleRate` 0.1 or lower in production).

## Alert starter set
| Alert | Condition (adapt to traffic) | Severity |
|---|---|---|
| High error rate | 5xx share over 2% for 5 min | page |
| Health failing | `/health` fails 3 consecutive probes | page |
| Not ready | `/ready` 503 for 5 min | page |
| Latency | p95 above agreed SLO for 10 min | ticket |
| Queue growth | depth rising for 15 min | ticket |
| Disk | above 85% used | ticket |
| Error spike | new error type in tracker after deploy | ticket |

Express as Prometheus rules where Prometheus exists:
```yaml
- alert: HighErrorRate
  expr: sum(rate(http_requests_total{status_class="5xx"}[5m])) / sum(rate(http_requests_total[5m])) > 0.02
  for: 5m
  labels: { severity: page }
```
When no alerting backend exists, deliver the table above to the user as a proposal and list what is needed (channel, tool). Do not claim alerts are active.

## Tracing and propagation
Forward `X-Request-Id` (or W3C `traceparent`) on every outgoing HTTP call and into queued job payloads; the job logger restores it so one id follows a request across services.

## Verification recipe
```
curl -i localhost:$PORT/health            # 200
curl -i localhost:$PORT/ready             # 200; stop DB, repeat -> 503
curl -s -H 'X-Request-Id: abc123' -i localhost:$PORT/some-route | grep -i x-request-id
<app output> | grep abc123                # id appears in log lines
curl -s localhost:$PORT/metrics | head    # counters present after traffic
```
