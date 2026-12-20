# Common error patterns and where to look

Open this file at step 2-3 when the error message matches a pattern below and the cause is not obvious.

## Null / undefined / None

| Message | Usual origin | Check |
|---|---|---|
| `Cannot read properties of undefined (reading 'x')` | Missing key, async data not loaded, wrong destructuring | Print the object one level up; trace where it is assigned |
| `Call to a member function x() on null` (PHP) | Query returned no row, relation not loaded, missing DI binding | Check the query result and `find` vs `findOrFail` |
| `AttributeError: 'NoneType' object has no attribute` | Function returned None on a branch | Search all `return` paths of the callee |
| `nil pointer dereference` (Go) | Unchecked error before use | Look at the line above: was `err` handled? |

## Type and data shape

- JSON field renamed or snake_case vs camelCase mismatch: print the raw payload.
- String vs number comparison (`"1" == 1`, `"10" < "9"`): print `typeof` / `gettype` / `type()`.
- Date and timezone off by hours or a day: print the value in UTC and local; check server vs client zone.
- Float equality or rounding: print with full precision; use integers for money.
- Encoding (`UTF-8`, BOM, mojibake): print bytes of the offending value.

## Imports, modules, builds

- `Module not found` / `Class not found` / `ImportError`: check exact path case (macOS is case-insensitive, Linux is not), package present in the manifest, autoload dump (`composer dump-autoload`), circular import.
- Works after reinstall only: stale cache or lockfile drift. Run a clean install with the project's package manager and compare.
- Different behavior between dev and prod build: minification, tree shaking, env var inlined at build time.

## Async, concurrency, state

- Unawaited promise or coroutine: the error surfaces later or never. Search for missing `await`.
- Stale closure or captured loop variable: print the value inside the callback.
- Shared mutable state between requests or tests: look for module-level variables, singletons, static properties.
- Race: result depends on timing. Add a deterministic delay to one side; if the failure changes, it is a race.
- Deadlock or hang: dump stacks, list open locks and pending network calls.

## Database

- Unique or foreign key violation: print the exact row values and existing rows.
- N+1 or timeout: enable query logging and count queries per request.
- Transaction not committed or rolled back silently: find the transaction boundary and any swallowed exception.
- Migration state differs between environments: compare the migrations table.

## HTTP and network

- 401/403: check token presence, expiry, scopes, and which environment's key is loaded (name only, never print it).
- CORS error in browser: inspect the preflight response headers, not the page error.
- 404 on a route that exists: check base path, trailing slash, method, and router order.
- Timeout: check DNS, proxy, and the timeout configured on each hop.

## Config and environment

- Variable undefined: check the loader order (`.env` vs process env), the variable name, and whether the process was restarted after the change.
- Wrong runtime version: print `node -v`, `php -v`, `python3 -V`, `go version` as seen by the failing process, not your shell.
- Permissions: check file mode, owner, and the user running the process.

## When the bug is in a dependency

1. Confirm with a minimal script that calls the dependency alone.
2. Check the installed version against the changelog and issue tracker.
3. Prefer a documented workaround or a version bump; never patch files in `node_modules` or `vendor`.
