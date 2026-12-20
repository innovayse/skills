# Design checklist for step 5 and step 8

Open this file at step 5 (design the change) and again at step 8 (risks). Skip rows that do not apply, but state "n/a" for layers the feature plainly touches.

## Layers to cover

| Layer | Questions to answer in the plan |
|---|---|
| Data model | New tables or columns? Types, nullability, defaults, indexes, unique constraints, foreign keys. Backfill needed for existing rows? Soft delete? |
| Migration | Reversible? Safe on a large table (no long lock)? Order relative to the code deploy (expand, deploy, contract)? |
| API / interface | Route or function signature, request and response shape, status codes, pagination, idempotency, versioning, breaking change? |
| Validation | Where validated (client, server, schema)? Limits (length, size, rate)? Error messages? |
| Authorization | Who may call it? Ownership checks, roles, tenant isolation. Is the check server-side? |
| Business logic | Where it lives (service, model, handler) following the repo pattern. Transaction boundary. Side effects (email, queue, webhook). |
| State and async | Jobs, retries, ordering, duplicates, timeouts, cancellation. |
| UI | Screens and states: loading, empty, error, success, disabled. Accessibility, responsive, i18n keys. |
| Config | New env vars (names, defaults, where documented), feature flags. |
| Observability | Logs, metrics, audit trail, error reporting. No secrets or personal data in logs. |
| Performance | Expected data size, N+1 queries, caching, pagination, indexes. |
| Security | Input injection, output escaping, file upload limits, secrets handling, dependency risk. |
| Compatibility | Old clients, old data, other services reading the same table or event. |
| Docs | README, API reference, changelog, migration notes. |

## Choosing between approaches

List at most three. For each give: how it works, files affected, cost, risk. Pick one with a one-line reason. Prefer, in order:
1. Reuse of an existing pattern or helper in the repo.
2. The smaller diff when value is equal.
3. The reversible option when uncertain.

Ask the user (once, batched) when the options differ in: public API shape, data model, breaking behavior, cost, or user-visible behavior.

## Step sizing rules

- One step changes one concern and leaves build, lint, and existing tests passing.
- A step touches at most about 5 files; split otherwise.
- Order: schema and types, then core logic, then interfaces (API), then UI, then docs and cleanup.
- Put risky or uncertain work first so failure shows early.
- Each step has a verify command that can actually run in this repo (use `scripts/detect-stack.sh` to find the right commands).

## Risk register format

| Risk | Likelihood | Impact | Mitigation | Owner/decision |
|---|---|---|---|---|
| Migration locks large table | medium | high | add column nullable, backfill in batches, then constrain | plan step 2 |

## Acceptance criteria format

Write each as given/when/then and make it checkable by a command, a test, or a visible UI state.

Good: "Given a user without the `admin` role, when they call `DELETE /api/items/:id`, then the response is 403 and the row remains."
Bad: "Deletion is secure."

## Rollout and rollback

- Feature flag for user-visible or risky behavior; name the flag and its default.
- Data changes: state the rollback (down migration, restore step) or state "irreversible" and require confirmation.
- Deployment order when schema and code must ship separately.
- How to confirm success after release (log line, metric, manual check).
