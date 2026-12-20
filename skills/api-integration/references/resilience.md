# Resilience patterns for outbound calls

Open at procedure steps 4, 7, 8 and 9.

## Timeouts (always set both)
| Stack | Setting |
|---|---|
| Node fetch | `fetch(url, {signal: AbortSignal.timeout(10_000)})` |
| axios | `axios.create({timeout: 10000})` |
| got | `got(url, {timeout: {request: 10000}})` |
| Python requests | `requests.get(url, timeout=(3.05, 10))` (connect, read) |
| httpx | `httpx.Client(timeout=httpx.Timeout(10.0, connect=3.0))` |
| PHP Guzzle | `['connect_timeout' => 3, 'timeout' => 10]` |
| Laravel Http | `Http::timeout(10)->connectTimeout(3)` |
| Go | `&http.Client{Timeout: 10*time.Second}`; per call `context.WithTimeout` |
| Rust reqwest | `Client::builder().timeout(Duration::from_secs(10)).connect_timeout(Duration::from_secs(3))` |
| .NET | `HttpClient.Timeout`, plus a `CancellationToken` |

## Retry policy
Retry when ALL hold: method is idempotent (GET/HEAD/PUT/DELETE, or POST with idempotency key) AND failure is transient.

| Outcome | Retry? |
|---|---|
| Connection reset, DNS failure, timeout | yes |
| 408, 425, 429, 500, 502, 503, 504 | yes |
| 400, 401, 403, 404, 409, 422 | no |
| 401 with refreshable token | refresh once, retry once |
| 2xx with unparseable body | no; raise a schema error |

Algorithm: `delay = min(cap, base * 2^attempt) * random(0.5..1.0)`, base 0.5s, cap 8s, max 3 attempts total. If `Retry-After` is present (seconds or HTTP-date) wait at least that long, bounded by your cap policy. Apply a total deadline across attempts so retries cannot exceed the caller's budget.

## Idempotency keys
For non-idempotent POST (payments, orders): generate a UUID per logical operation, store it before the first attempt, send it in `Idempotency-Key` (or vendor-specific header), reuse it on every retry.

## Rate limits
- Read vendor headers (`X-RateLimit-Remaining`, `X-RateLimit-Reset`, `Retry-After`). On 429, pause that client, not the whole process.
- Bulk jobs: client-side limiter (token bucket) set to ~80% of vendor limit; concurrency cap 2-5.

## Circuit breaker (only if the vendor is on a hot path)
Open after 5 consecutive failures or >50% failures in 30s; half-open probe after 30s. While open, fail fast with the "unavailable" error type or serve a fallback.

## Error mapping table
| Vendor signal | App error type | User-facing |
|---|---|---|
| 401/403 | `UpstreamAuthError` | "Integration is not authorized" (alert ops) |
| 404 | `NotFoundError` | "Item not found" |
| 400/422 | `UpstreamValidationError` | field messages if safe |
| 429 | `RateLimitedError` (+retryAfter) | "Try again in N seconds" |
| 5xx/timeout | `UpstreamUnavailableError` | "Service temporarily unavailable" |
Keep status, vendor error code and request id in the error `cause`/log, not in user text.

## Pagination loops
- Cursor/next-link: loop until empty, hard cap pages (e.g. 1000), stop on repeated cursor.
- Offset: stop when a page returns fewer than `limit`.
- Respect rate limits between pages.

## Response validation
Parse into typed objects at the boundary (zod, pydantic, Go structs with required checks, DTO classes). On mismatch raise a schema error that logs the field path but not the full payload when it may contain PII.
