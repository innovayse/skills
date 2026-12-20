---
name: error-handling
description: Adds or fixes error handling so failures are caught at the right layer, typed, logged once and shown safely. Use when asked to "handle errors", "fix unhandled exceptions", "add try/catch", "improve error messages". Not for debugging a bug (debugging) or log setup (logging-monitoring).
---

# Error Handling

Deliver failure paths that never crash silently, never leak internals, and give callers and users an actionable result.

## Inputs to collect
- Detect the stack: `ls package.json composer.json pyproject.toml go.mod Cargo.toml`.
- Find current smells: run `scripts/find-error-smells.sh` (scans files changed vs HEAD, or pass paths; flags empty catch, bare except, ignored Go errors, unwrap, log-and-rethrow; `-h` for usage).
- Find an existing error class/base or global handler: `grep -rniE "class .*Error|ErrorHandler|exception handler|errorMiddleware|ErrorBoundary" . | head`.
- Read the failing code path and its callers. Run `git diff --stat` to see scope.
- Ask the user only if unclear: what the user-visible behavior should be on failure (retry, message, fallback).

## Procedure
1. List the failure modes of the target code: invalid input, not found, permission, network/timeout, dependency down, unexpected bug.
2. Reuse the project's error types (per-stack base classes and wrapping syntax: `references/patterns-by-stack.md`). If none → add a small base error with `code`, `message`, `cause`, and subclasses per category (validation, not found, auth, conflict, upstream, internal).
3. Throw/return errors at the point of failure with context (operation, identifiers, never secrets). Wrap lower-level errors keeping the cause (`new Error(msg, {cause})`, `raise X from e`, `fmt.Errorf("...: %w", err)`).
4. Catch only where you can act: recover, retry, translate, or report. Do not catch to ignore. Remove empty catch blocks.
5. Handle async failures: await every promise, add `.catch` on fire-and-forget, check goroutine/task results.
6. Add one global boundary (entry-point table, category-to-status map and log fields: `references/boundary-mapping.md`): HTTP error middleware/handler, UI error boundary, CLI top-level handler, process-level `unhandledRejection`/panic handler that logs and exits non-zero.
7. Map errors to outputs at that boundary: known errors → proper status/message; unknown → generic 500/"Something went wrong" plus a correlation id.
8. Log each error once, at the boundary, with stack and context. Do not log and rethrow at every layer.
9. Release resources in `finally`/`defer`/context managers. Make retries bounded and only for transient errors.
10. For user-facing text state what happened and what to do next; keep technical detail in logs.

## Verification
- Run build/typecheck/lint for the stack.
- Trigger each handled failure (bad input, missing record, dependency off) and confirm the response, exit code and log entry.
- Run `scripts/find-error-smells.sh` on the changed files; it must print `no smells found` (or every hit must be justified in the report).
- Walk the checklist at the end of `references/boundary-mapping.md`.
- Do not write or edit test files unless the user asks.

## Output
```
Failure modes covered: <list>
Changes: <files and what each does>
Boundary: <where errors are logged and translated>
Verified: <commands, triggered cases, results>
Not covered: <remaining gaps>
```

## Rules
- NEVER swallow errors silently.
- NEVER expose stack traces, SQL, tokens or paths to end users.
- NEVER use catch-all handlers that hide programmer bugs; rethrow unknown errors.
- MUST preserve the original error as cause when wrapping.
- MUST keep behavior unchanged on the success path; minimal diff.

## Common mistakes
- `catch (e) {}` or `except: pass` → handle, translate, or remove the catch.
- Log and rethrow at every layer → log once at the boundary.
- Returning generic "error" for all cases → use typed errors with codes.
- Unawaited promises → await or attach `.catch`.
- Retrying permanent errors → retry only transient ones, with a cap.
