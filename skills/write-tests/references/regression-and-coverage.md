# Regression tests, flakiness and coverage

Open this file for step 8 (regression), step 10 (coverage), or when a new test is flaky or fails unexpectedly.

## Regression test procedure
1. Reproduce the bug as a minimal input that triggers it.
2. Write the test with that exact input and the correct expected result.
3. Run it against the unfixed code. It must fail, and the failure message must match the bug (not a syntax error, import error or missing fixture). Record the failure line.
4. Apply or confirm the fix (only if the user asked for the fix; otherwise report).
5. Run again: it passes. Run the surrounding suite: no new failures.
6. Name the test after the behavior, and add a short comment only if the reason is not obvious (an issue id is fine).
If the unfixed code is not available (already fixed), temporarily revert only the fix hunk locally to check, then restore it; tell the user you did this.

## Coverage commands
| Stack | Command | Report |
|---|---|---|
| vitest | `npx vitest run --coverage` | `coverage/` text table |
| jest | `npx jest --coverage --collectCoverageFrom='<glob>'` | text table |
| pytest | `pytest --cov=<pkg> --cov-report=term-missing` | missing line numbers |
| phpunit | `vendor/bin/phpunit --coverage-text` | needs Xdebug or PCOV |
| pest | `vendor/bin/pest --coverage` | |
| go | `go test ./... -coverprofile=c.out && go tool cover -func=c.out` | per function |
| rust | `cargo llvm-cov` or `cargo tarpaulin` | if installed |
| dotnet | `dotnet test --collect:"XPlat Code Coverage"` | |
| java | `mvn test jacoco:report` | |
Procedure: run before writing (record numbers for the target files), write tests, run again, report before -> after per file. Look at uncovered lines and branches, not only the percentage. Do not chase 100 percent: skip trivial getters, generated code, and glue that tests would only mirror.
If the coverage tool is not installed, report "not measured" and why. Do not install it without asking.

## Flaky test diagnosis
Run the new test file 3 times, and in random/reverse order when the framework supports it (`--randomize`, `-p no:randomly`, `--shuffle`).
| Cause | Signal | Fix |
|---|---|---|
| shared state between tests | passes alone, fails in suite | reset in setup/teardown; unique data |
| time | fails near midnight, month end, DST | freeze the clock |
| randomness | different failure each run | seed or inject |
| async not awaited | intermittent, passes with `sleep` | await the condition or promise |
| ordering of unordered data | list order differs | sort before compare or compare as sets |
| real network or port | fails offline or in parallel | fake the boundary; use an ephemeral port |
| timeouts too tight | fails on slow machine | wait for an event, not a fixed delay |

## When a test fails after you write it
1. Read the failure; decide from the code's documented or intended behavior whether the test expectation or the code is wrong.
2. Test wrong -> fix the test. Code wrong -> do not edit production code; report the bug with the failing input, mark the test as expected-to-fail only if the repo has a convention for it and the user agrees.
3. Never loosen an assertion to make it pass.

## Final check before reporting
- [ ] New tests fail when the behavior is broken (mutate the code mentally or actually revert, if cheap).
- [ ] No always-true assertions (`expect(x).toBeDefined()` alone, `assert True`).
- [ ] Fixtures contain no real secrets or personal data.
- [ ] Only test files and test helpers changed (`git diff --stat`).
- [ ] Suite for the area passes; counts reported with the command.
