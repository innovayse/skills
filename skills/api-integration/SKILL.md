---
name: api-integration
description: Integrates a third-party or internal HTTP API into the codebase with typed client, auth, timeouts, retries, rate limits and error mapping. Use when asked to "integrate X API", "call this webhook/endpoint", "add Stripe/Slack/etc. client". Not for building your own endpoints (rest-api).
---

# API Integration

Deliver a small, isolated client for an external API that is typed, time-bounded, retry-safe and verified against the real or documented responses.

## Inputs to collect
- Detect the stack: `ls package.json composer.json pyproject.toml requirements.txt go.mod Cargo.toml`.
- Find the existing HTTP client and config pattern: run `scripts/scan-http-calls.sh .` (lists call sites and flags files with no timeout; `-h` for usage).
- Find where secrets live: `ls .env* ; grep -rn "process.env\|os.environ\|getenv" . | head`.
- Read the API docs the user gave (auth type, base URL, rate limits, pagination, error format, webhook signing).
- Ask the user only if missing: which endpoints are needed, sandbox vs production credentials, and where the key is stored.

## Procedure
1. List the exact endpoints and fields needed. Do not wrap the whole API.
2. Create one module/class for the integration (e.g. `integrations/<vendor>`). Reuse the project's HTTP library; add no new dependency if one exists.
3. Read base URL, key and secrets from config/env. Add the new variable names to `.env.example` with empty values.
4. Set an explicit timeout on every request (connect and total, default 10s). Per-stack settings are in `references/resilience.md`.
5. Implement auth exactly as documented (bearer, API key header, OAuth refresh, HMAC signature). Cache and refresh tokens before expiry.
6. Define types/DTOs for requests and responses. Parse and validate responses at the boundary; do not pass raw JSON through the app.
7. Retry only idempotent calls (policy table, backoff formula and idempotency keys: `references/resilience.md`) (GET, or calls with an idempotency key) on network errors, 429 and 5xx: exponential backoff with jitter, max 3 attempts, honor `Retry-After`. Never retry 4xx other than 429.
8. Map vendor errors to the app's error types (mapping table in `references/resilience.md`): auth failure, not found, validation, rate limited, unavailable. Keep the vendor message in the cause, not in user-facing text.
9. For pagination loop until the cursor/next link is empty, with a hard page cap.
10. For incoming webhooks (full order of operations in `references/webhooks.md`) verify the signature on the raw body, check timestamp tolerance, and handle duplicate deliveries idempotently.
11. Log request id, status and latency. Redact tokens and personal data.

## Verification
- Run build/typecheck/lint for the detected stack.
- Call the real sandbox or run a one-off script with a recorded sample payload; confirm parsed output matches the types.
- Confirm a forced timeout and a 429/500 response take the retry/error path (use a stub server or temporary bad URL).
- For webhooks, check a captured delivery offline with `scripts/verify-webhook-signature.py body.bin --signature <v> [--timestamp <ts>]` (secret via `WEBHOOK_SECRET` env var).
- Re-run `scripts/scan-http-calls.sh` on the new module; it must report OK.
- Run `git diff` and confirm no keys or tokens are in the diff.

## Output
```
Integration: <vendor> in <path>
Endpoints wrapped: <list>
Config added: <env var names>
Resilience: timeout <n>s, retries <n>, rate-limit handling <yes/no>
Verified: <commands and result>
Open items: <missing creds, unverified calls>
```

## Rules
- NEVER hardcode or commit secrets; NEVER log them.
- MUST set timeouts on all outbound calls.
- NEVER retry non-idempotent requests without an idempotency key.
- MUST verify webhook signatures before processing.
- NEVER claim the integration works if only mocked; state what was not called live.
- Keep vendor-specific code behind one module boundary.

## Common mistakes
- No timeout, so a hung vendor blocks the app → set connect and total timeouts.
- Retrying on every error → retry only network, 429, 5xx.
- Trusting response shape → validate at the boundary.
- Verifying webhook signature on parsed JSON → use the raw body bytes.
- Forgetting `.env.example` → add every new variable.
