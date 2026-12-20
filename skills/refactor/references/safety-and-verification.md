# Safety net and verification for refactors

Open this file at Procedure steps 1, 2, 5 and 10.

## Baseline procedure
1. `git status --short` -> note unrelated dirty files; never include them in your edits.
2. Run `scripts/detect-checks.sh` -> pick build, lint, typecheck, test commands.
3. Run each; record exit status and a one-line summary (counts of passed/failed tests, warning counts).
4. If a baseline check fails before any edit -> record exactly which, tell the user, continue only for scopes unaffected, or stop if the failure covers the target.

## When there is no test coverage
Do not write tests (unless the user asked). Build a before/after comparison instead:
- Pure function: write a throwaway script in the scratch directory (not in the repo) that calls it with 10 to 20 representative inputs and prints results; run before and after; `diff` the outputs.
- CLI: run with fixed arguments before and after; `diff` stdout and exit status.
- HTTP endpoint: `curl -s` fixed requests against a local server before and after; `diff` bodies (strip volatile fields such as timestamps).
- UI: run the dev server, load the page, compare rendered text or screenshots.
- Build output: compare bundle or compiled output size and exports where relevant.

## Per-step checks (fast)
| Stack | Command |
|---|---|
| TypeScript | `npx tsc --noEmit` |
| JS lint | `npx eslint <touched files>` |
| PHP | `php -l <file>`; `vendor/bin/phpstan analyse <paths>` if configured |
| Python | `python3 -m compileall -q <paths>`; `ruff check <paths>`; `mypy <paths>` if configured |
| Go | `go build ./...` and `go vet ./...` |
| Rust | `cargo check` |
| .NET | `dotnet build --no-restore` |
| Java | `mvn -q -DskipTests compile` or `./gradlew compileJava` |
Run the full test suite at the end, and after any step that touches shared code.

## Reverting a bad step
- Inspect with `git diff <file>`. Undo only your edits to files you changed: `git restore <file>` is allowed only if the file had no pre-existing uncommitted changes. If it did, undo by hand with edits.
- Never use `git reset --hard` or `git checkout .`.

## Post-refactor verification checklist
- [ ] Every baseline command re-run; statuses equal or better.
- [ ] `scripts/find-usages.sh <old-name>` shows zero references to removed or renamed names.
- [ ] `git diff --stat` lists only in-scope files; no incidental formatting.
- [ ] No exported symbol disappeared or changed signature (compare `git diff` for `export`, `public`, `pub `, capitalized Go names).
- [ ] Comments and docs that mention old names updated.
- [ ] Behavior comparison done where tests do not cover it.
- [ ] No new dependency, no config change unless required by a move.

## Behavior-preservation traps
- Order of evaluation and side effects when reordering statements.
- Exceptions: a changed exception type or message may be caught elsewhere.
- Defaults: a parameter default moved to another layer changes callers that pass `undefined`.
- Equality: `==` to `===`, `is` vs `==`, float comparison.
- Async: sequential `await`s turned parallel (or reverse) change ordering.
- Mutation: returning a copy instead of the same object breaks identity-sensitive callers.
- Import side effects: module load order, registrations done at import time.
- Hoisting and scoping (`var`, closures in loops).
