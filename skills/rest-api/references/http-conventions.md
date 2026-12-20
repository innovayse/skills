# HTTP API conventions

Open this file at steps 1-3 and 7-9 of the procedure. Project conventions override anything here.

## Method selection
| Intent | Method | Idempotent | Body | Success |
|---|---|---|---|---|
| Read one/many | GET | yes | none | 200 |
| Create | POST | no | yes | 201 + `Location` |
| Replace whole resource | PUT | yes | full | 200 or 204 |
| Partial update | PATCH | should be | partial | 200 or 204 |
| Remove | DELETE | yes | none | 204 (repeat call: 204 or 404, pick one and keep it) |
| Action that is not CRUD | POST on a sub-resource (`POST /orders/42/cancel`) | no | optional | 200/202 |

Use 202 Accepted when work is queued; return a status resource URL.

## Status code decision table
| Situation | Code |
|---|---|
| Body unparseable, wrong content type | 400 (415 for unsupported media type) |
| No/invalid credentials | 401 + `WWW-Authenticate` |
| Authenticated but not allowed (incl. other user's resource, if existence may be revealed) | 403 |
| Resource missing, or existence must be hidden from caller | 404 |
| Unique constraint, version mismatch, state conflict | 409 |
| Precondition header failed (`If-Match`) | 412 |
| Well-formed but fails validation | 422 (or 400 if the project uses 400) |
| Rate limit | 429 + `Retry-After` |
| Unhandled bug | 500 (generic body) |
| Dependency down | 502/503/504 |

Pick 400 vs 422 once per project; copy what sibling routes do.

## Error body
Default shape when the project has none:
```json
{"error":{"code":"validation_failed","message":"Invalid input","details":[{"field":"email","issue":"must be a valid email"}],"request_id":"req_123"}}
```
- `code`: stable machine string, snake_case. `message`: human text, safe to display.
- `details`: per-field problems for 4xx only. Never include stack, SQL, file paths.
- Always include a request/correlation id when the project has one.

## Pagination
- Offset: `?limit=20&offset=40` (or `page`/`per_page`). Cap `limit` (default 20, max 100). Response: `{"data":[...],"total":N}`.
- Cursor (preferred for large or changing sets): `?limit=20&cursor=<opaque>`. Response: `{"data":[...],"next_cursor":"..."|null}`. Cursor encodes the sort key + unique tiebreaker.
- Always apply a deterministic sort including a unique column (`ORDER BY created_at, id`).
- Filtering: `?status=open&created_after=2024-01-01`. Whitelist filterable fields; reject unknown with 400.

## Request/response shape
- JSON keys: copy the project (camelCase or snake_case), never mix.
- Timestamps: ISO 8601 UTC (`2024-05-01T12:00:00Z`). Money: integer minor units + currency code.
- IDs: strings in JSON when they may exceed 2^53.
- Do not return password hashes, tokens, internal flags. Use an explicit response DTO/serializer, not the raw DB row.
- Empty collection: `200` with `[]`, not 404.

## Versioning and deprecation
1. Additive changes (new optional field/endpoint) need no version.
2. Breaking change: new path prefix (`/v2/...`) or header version, per project style.
3. Mark old: response headers `Deprecation: true` and `Sunset: <HTTP-date>`, optional `Link: <new-url>; rel="successor-version"`; add a docs note.
4. Keep old behavior until the sunset date and until logs show no callers.

## Caching and concurrency (when relevant)
- GET responses: `ETag` + `If-None-Match` -> 304.
- Lost-update protection: `ETag`/`If-Match` or a `version` field -> 412/409 on mismatch.
- POST that must not duplicate: accept `Idempotency-Key` header and store result for 24h.
