# Boundaries: where to translate and log

Open at procedure steps 6-8 and 10.

## Principle
Inner layers throw typed errors with context. Exactly one outer layer per entry point catches everything, logs once, and converts to the output format.

| Entry point | Boundary | Output on known error | Output on unknown error |
|---|---|---|---|
| HTTP API | error middleware / exception handler | status + `{error:{code,message,request_id}}` | 500 + generic message + request_id |
| UI (web) | error boundary + data-layer error state | inline message with next action | fallback screen + "Reload" + report id |
| CLI | top-level `main` wrapper | message to stderr, exit code 1-2 | "unexpected error" + log path, exit code 70 or 1 |
| Queue/worker job | job runner wrapper | retry or dead-letter by error class | log, dead-letter after max attempts |
| Cron/script | top-level wrapper | non-zero exit | non-zero exit |
| Event handler/webhook | handler wrapper | 2xx for permanent skip, 5xx for retryable | 5xx |

## Error category to output
| Category | HTTP | Retry? | Log level |
|---|---|---|---|
| Validation | 400/422 | no | info |
| Auth missing/invalid | 401 | no | info |
| Forbidden | 403 | no | warn |
| Not found | 404 | no | info |
| Conflict | 409 | no (re-read first) | info |
| Rate limited | 429 | after delay | warn |
| Upstream failure | 502/503/504 | yes, bounded | warn then error on final |
| Bug / invariant broken | 500 | no | error with stack |

## Log record fields
`level, message, error.code, error.name, error.stack (unknown/5xx only), cause chain, request_id, user_id (not email), operation, duration_ms`. Redact tokens, passwords, card numbers, full payloads.

## User message formula
`<what happened>. <what to do next>.` Examples:
- Good: "We could not save your changes because the title is empty. Enter a title and try again."
- Good: "Payment service is unavailable. Your card was not charged. Try again in a minute."
- Bad: "Error 500", "Something went wrong" alone with no next step (use only for unknown errors, always with a reference id), "NullPointerException at ...".

## Partial failure rules
- Batch operations: collect per-item results, return both successes and failures, never abort silently after the first error unless atomicity is required (then use a transaction).
- Cleanup: use `finally`/`defer`/context managers; if cleanup also fails, log it and keep the original error as primary.
- Fallbacks (cache, default value) must be logged at warn; never fall back for auth or data-integrity errors.

## Checklist
- [ ] one catch-all at each entry point
- [ ] unknown errors never expose message text to users
- [ ] request/correlation id generated at the edge and present in logs and responses
- [ ] non-zero exit codes for failed CLI/jobs
- [ ] no log-and-rethrow in inner layers
- [ ] `scripts/find-error-smells.sh` returns no hits on changed files
