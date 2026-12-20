---
name: write-tests
description: Add or fix automated tests that follow the project's framework and conventions. Use when asked to write tests, increase coverage, add a regression test, or repair broken tests. Not for debugging production failures (debugging) or CI log triage (fix-ci).
---

# Write tests

Add tests that fail without the behavior under test, pass with it, and match the project's existing test style.

## Inputs to collect
- Target: file, function, endpoint, or bug to cover. Ask the user only if the target is not identifiable.
- Run `scripts/detect-test-framework.sh` first; it prints framework, run-all/one-file/coverage commands, test directories, naming pattern and two sample tests. Manual detection: `package.json` (jest, vitest, mocha, playwright, cypress), `composer.json` (phpunit, pest), `pyproject.toml`/`pytest.ini` (pytest), `go.mod` (`go test`), `Cargo.toml` (`cargo test`).
- Find conventions: `ls` the test folders; read two existing tests for naming, imports, fixtures, mocking and assertion style.
- Find the run command in scripts or Makefile and the coverage command if coverage is the goal.

## Procedure
1. Read the code under test completely: inputs, outputs, branches, side effects, error paths.
2. Read the nearest existing test file and copy its structure, location, and naming pattern.
3. List cases before writing (case design and per-stack syntax in `references/test-patterns.md`): happy path, boundaries (empty, zero, max, null), invalid input, error handling, each branch, and for a bug the exact failing input.
4. Write one test per behavior. Name each by behavior, e.g. `returns 404 when user is missing`.
5. Structure each test as arrange, act, assert. Assert on outputs and observable effects, not on internal calls.
6. Use existing fixtures, factories and helpers. Mock only external boundaries (network, clock, filesystem, third-party APIs); keep project logic real.
7. Make tests deterministic: fixed time, seeded randomness, no order dependence, no real network, isolated data with cleanup.
8. For a regression test (procedure in `references/regression-and-coverage.md`) → run it first against the unfixed code and confirm it fails for the right reason, then against the fix.
9. Run the new tests alone, then the whole suite for the area. If a test fails → decide from the code's intended behavior whether the test or the code is wrong; do not alter assertions just to pass.
10. If coverage is the goal (run `scripts/find-untested.sh [src-dir]` to list files without a matching test, then use the commands in `references/regression-and-coverage.md`) → run the coverage command and report the before and after numbers for the target files.

## Bundled files
- `scripts/detect-test-framework.sh [dir]`: run in Inputs to collect. Read-only; does not run tests.
- `scripts/find-untested.sh [src-dir]`: run when the goal is coverage; name-based heuristic, confirm with coverage output.
- `references/test-patterns.md`: open at steps 3 to 7; case checklist, mocking rules, syntax per stack.
- `references/regression-and-coverage.md`: open at steps 8 and 10 and for flaky or failing new tests.

## Verification
- New tests pass: run the single file or test name.
- Whole related suite passes with no new failures or warnings.
- Run the new tests twice more to confirm no flakiness.
- `git diff --stat` shows only test files and necessary test helpers.

## Output
```
Target: <file/function/bug>
Tests added: <file: count, list of behaviors covered>
Not covered: <gaps and reason>
Result: <command, passed/failed counts>
Coverage: <before -> after, or "not measured">
Production code changed: <yes/no>
```

## Rules
- MUST follow the framework and conventions already in the repo; add no new test dependency without asking.
- NEVER weaken, delete, or skip an existing test to get green.
- NEVER edit production code unless the user asked; report a discovered bug instead.
- NEVER depend on real network, real clocks, or shared mutable state.
- NEVER write assertions that always pass (empty expectations, snapshots of unreviewed output).
- NEVER write secrets or real user data into fixtures.
- Keep the diff to test files.

## Common mistakes
- Mocking the unit under test → mock only its dependencies at the boundary.
- Asserting implementation details → assert results visible to callers.
- One giant test for many behaviors → split so a failure names the broken behavior.
- Testing only the happy path → add error and boundary cases from step 3.
- Regression test never seen failing → run it against the unfixed code first.
