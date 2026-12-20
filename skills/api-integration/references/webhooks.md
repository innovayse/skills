# Receiving webhooks

Open at procedure step 10.

## Required order of operations
1. Read the RAW body bytes before any JSON parsing. Configure the framework accordingly:
   - Express: `express.raw({type: 'application/json'})` on that route.
   - Fastify: `addContentTypeParser` returning the buffer, or `rawBody` option.
   - Next.js route handler: `await req.text()`.
   - Flask: `request.get_data()`. Django: `request.body`. FastAPI: `await request.body()`.
   - Laravel: `$request->getContent()`. Go: `io.ReadAll(r.Body)`.
2. Read signature header; reject with 400/401 if missing.
3. Recompute HMAC with the stored secret over the exact payload the vendor documents (`body`, or `timestamp + "." + body`).
4. Compare with a constant-time function (`crypto.timingSafeEqual`, `hmac.compare_digest`, `hash_equals`, `hmac.Equal`). Never `==`.
5. Check timestamp tolerance (default 5 min) to block replay.
6. Only now parse JSON.
7. Deduplicate: store the event id (unique index); if seen, return 200 without reprocessing.
8. Persist or enqueue the event, return 2xx quickly (under a few seconds). Do heavy work asynchronously.
9. Return non-2xx only for transient failures you want redelivered.

## Signature header variants
| Vendor style | Signed string | Encoding |
|---|---|---|
| GitHub | body | hex, header `sha256=<hex>` |
| Stripe | `t.<body>` | hex, header `t=...,v1=...` |
| Slack | `v0:<ts>:<body>` | hex, header `v0=<hex>` |
| Generic | body | base64 or hex |
Follow the vendor doc; the table is only a map of what to look for.

## Offline check
Save the received body to a file exactly as bytes, then:
`WEBHOOK_SECRET=... scripts/verify-webhook-signature.py body.bin --signature <value> [--timestamp <unix>]`
Exit 0 = match, 1 = mismatch/outside tolerance, 2 = bad usage. Mismatch causes, in order of likelihood: body re-serialized after parsing, wrong secret (test vs live), wrong signed-string format, trailing newline added when saving.

## Idempotent handler skeleton (pseudocode)
```
raw = read_raw_body()
verify(raw, headers)            # 401 on failure
event = parse(raw)
if events.insert_if_absent(event.id) == false: return 200
enqueue(event)                  # worker does the work
return 200
```

## Checklist
- [ ] signature verified on raw bytes, constant-time compare
- [ ] timestamp tolerance enforced
- [ ] secret in env, listed in `.env.example`, never logged
- [ ] event id uniqueness enforced in storage
- [ ] handler returns fast; work queued
- [ ] unknown event types return 200 and are logged at info
