# Endpoint review checklist

Open before declaring the endpoint done. Tick every line or note why it does not apply.

## Contract
- [ ] Path uses plural nouns, lowercase, hyphen or project style; no verbs
- [ ] Method matches semantics; GET has no side effects
- [ ] Success status and body shape written down
- [ ] Every error status the handler can emit is documented
- [ ] Naming of fields matches sibling endpoints

## Input
- [ ] Path params typed and validated (uuid/int format)
- [ ] Query params whitelisted; `limit` has default and max
- [ ] Body validated: type, required, length, range, enum, format
- [ ] Unknown fields rejected or stripped per project norm
- [ ] Body size limit exists (framework default or explicit)
- [ ] Content-Type checked for write methods

## Security
- [ ] Same auth middleware as siblings, or explicit public marker
- [ ] Ownership/tenant check on every resource lookup (query by id AND owner)
- [ ] Role/permission check for admin-only actions
- [ ] Mass assignment prevented (allow-list of writable fields; no `role`, `is_admin`, `owner_id` from body)
- [ ] No secrets in URL/query; no PII in logs
- [ ] CORS/CSRF handled per project for browser callers
- [ ] Rate limit applied if siblings have one

## Behavior
- [ ] Handler thin; logic in service/repository
- [ ] DB writes that span rows use a transaction
- [ ] Not-found returns 404, not 200/500
- [ ] Duplicate create returns 409 (catch unique violation)
- [ ] List sort deterministic; pagination stable
- [ ] Response uses explicit DTO; no internal columns leaked
- [ ] Errors use project error shape; unknown errors become generic 500

## Docs and clients
- [ ] OpenAPI/Swagger/Postman/README entry added or updated
- [ ] Generated client types or shared DTO types updated
- [ ] CHANGELOG entry if the project keeps one
- [ ] Deprecated paths carry `Deprecation`/`Sunset`

## Verified with real requests
Use `scripts/check-endpoint.sh`:
- [ ] success (expected 200/201/204)
- [ ] invalid body (400/422)
- [ ] no credentials (401)
- [ ] other user's resource (403/404)
- [ ] missing id (404)
- [ ] response has no stack trace/SQL (script warns)
