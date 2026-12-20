# Code review checklist

Open this file at Procedure step 3. Walk the sections that match the changed code. Skip sections that do not apply; do not report "checked" items.

## 1. Correctness
- Conditions: inverted comparison, `=` vs `==`/`===`, `&&` vs `||`, negation precedence.
- Boundaries: `<` vs `<=`, off-by-one in slices, pagination (page 0 vs 1), empty collection, single element.
- Null handling: optional chaining hiding a missing value, `undefined` vs `null`, falsy zero/empty string treated as missing (`if (!count)`).
- Types: implicit coercion, integer overflow, float money math (use integer minor units or decimal), string vs number IDs.
- Async: missing `await`, un-awaited promise in `forEach`, `Promise.all` where one failure must not cancel others, unhandled rejection, callback called twice.
- State: mutation of shared or input objects, stale closures, state read after an await that may have changed it.
- Concurrency: check-then-act without lock or transaction, double submit, non-idempotent retry, read-modify-write on a counter.
- Resources: unclosed file/connection/stream, listener or timer never removed, transaction not rolled back on error.
- Errors: empty `catch`, error converted to success value, `finally` that overrides a return, error message lost on rethrow.
- Time: timezone assumptions, DST, `Date` mutation, comparing local vs UTC, clock used directly in logic.

## 2. Contracts and compatibility
- Changed function signature: grep every caller (`grep -rn "name(" .`), including dynamic and string references.
- Changed return shape or error type: every consumer updated?
- API response or event payload: removed/renamed field, type change, status code change. Is there a versioning or deprecation path?
- DB: new NOT NULL column without default, dropped column still read by old code during rollout, migration locks a large table, missing index for a new query filter, down migration present if the repo uses them.
- Config/env: new variable documented in `.env.example` and deploy config; missing value fails loudly.
- Feature flags: both flag states work; default is safe.

## 3. Edge cases and failure modes
- Input: empty, huge, unicode, whitespace-only, duplicate, unsorted, negative, malformed.
- External calls: timeout set, retry bounded, partial failure handled, response shape validated.
- Partial writes: multi-step update without a transaction leaves inconsistent data on failure.
- Limits: unbounded query, unbounded loop, unbounded request body or upload.

## 4. Tests
- New branch or behavior has a test that would fail without the change.
- Changed behavior: old assertions updated for the right reason, not loosened.
- Deleted or skipped tests: justified in the change.
- Tests assert results, not mocks being called; no real network or clock.
(Report gaps; do not write tests unless asked.)

## 5. Security basics (deep audit goes to the security-review skill)
- Untrusted input reaching SQL, shell, file path, HTML, URL fetch.
- New route without auth or ownership check.
- Secret, token or PII in code, logs, error messages.

## 6. Performance basics
- Query or HTTP call inside a loop (run `performance/scripts/find-n-plus-one.sh` if available).
- Full-collection load where a page or stream suffices.
- Repeated expensive work that could be hoisted out of a loop or render.

## 7. Maintainability (lowest priority)
- Follows repo naming, layout, error-handling and logging conventions.
- Dead code, commented-out code, leftover debug output, TODO without owner.
- Duplicated logic that already has a helper in the repo.
- Comment contradicts code.

## Severity guide
| Level | Definition | Examples |
|---|---|---|
| Blocker | Wrong result, data loss, crash, security hole on a normal path | inverted condition, missing auth check, migration drops data |
| Major | Likely bug on a realistic edge, or risky path with no test | unhandled null from API, race on double submit |
| Minor | Hurts maintainability, no wrong behavior | duplicated helper, unclear name |
| Nit | Pure style, only if repo rules require | formatting not caught by the linter |

## Verdict rule
- Any Blocker -> request changes.
- Majors only -> approve with comments or request changes (request changes if a Major is on a core path).
- Minors and Nits only -> approve with comments.
- Nothing found -> approve; say what was checked.
