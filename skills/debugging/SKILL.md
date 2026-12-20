---
name: debugging
description: Find the root cause of a bug, error, crash or wrong behavior by reproducing it, then apply a minimal fix. Use when "it throws", "doesn't work", "unexpected result", stack trace given. Not for failing CI logs (fix-ci) or slowness (performance).
---

# Debugging

Reproduce the failure, prove the root cause with evidence, apply the smallest fix, and confirm the symptom is gone.

## Inputs to collect
- Exact symptom: error message, stack trace, expected vs actual behavior. Ask the user only if no error text or repro steps exist and none can be found in the repo.
- Run `git status --short` and `git log --oneline -10` to see recent changes.
- Detect the stack and the run/test command: run `scripts/detect-stack.sh` (prints package manager, runtime versions, test/lint/build commands). Use its output instead of guessing commands.

## Procedure
1. Reproduce: run the failing command or test and capture the full output. If it cannot be reproduced → collect environment differences (versions, env vars, data, OS) and ask the user for them.
2. Read the stack trace from the top frame in project code, not the last line. If the message matches a known family (null access, import error, async, DB, HTTP, config), read the matching section of `references/error-patterns.md` for where to look. Open each project file named in it.
3. Locate the failing line and read the surrounding function, its callers, and the inputs it received.
4. Form one hypothesis. For technique choice (bisect, minimize input, race, per-stack debugger and single-test commands), read `references/techniques.md`. Test it with a log line, a debugger breakpoint, or a minimal script. Do not change behavior while testing.
5. If the bug is a regression → run `git bisect` or `git log -p -- <file>` to find the change that introduced it.
6. Confirm the root cause: you can explain why the failure occurs and predict the output for a changed input.
7. Fix the cause, not the symptom. Do not add a catch, null guard, or retry that hides the error unless the bad input is legitimately possible.
8. Remove all temporary logs, prints, and debug flags added in step 4.
9. Search for the same pattern elsewhere: `grep -rn "<pattern>" src`. Fix the same bug at other sites only if confirmed identical.
10. Re-run the original reproduction, then the project's test suite for the touched area.

## Bundled files
- `scripts/detect-stack.sh [dir]` - run before step 1. Read-only.
- `scripts/find-debug-leftovers.sh [diff-args]` - run after step 8 and again before reporting. Read-only; exit 1 means hits found.
- `references/techniques.md` - open at step 4 or 5.
- `references/error-patterns.md` - open at step 2 or 3 when the error is not self-explanatory.

## Verification
- Original repro command now passes or produces the expected output.
- Existing tests for the touched module pass (run the project's test command).
- `scripts/find-debug-leftovers.sh` exits 0 (scans added diff lines for `console.log`, `print`, `dd(`, `debugger`, `var_dump` and similar). Review each hit it reports; keep only intentional logging.

## Output
```
Symptom: <one line>
Root cause: <file:line, why it fails>
Fix: <what changed and why it addresses the cause>
Verified: <commands run and results>
Related: <other sites checked or "none">
```

## Rules
- MUST reproduce before fixing; if impossible, state that and mark the cause as unconfirmed.
- MUST show evidence for the root cause (output, value, trace), not a guess.
- NEVER silence errors, delete failing code paths, or skip tests to make output green.
- NEVER claim fixed without re-running the repro.
- NEVER run destructive commands (`git reset --hard`, `rm -rf`, DB drops) without asking.
- NEVER print or commit secrets found in env files or logs.
- Keep the diff minimal; no unrelated refactoring.

## Common mistakes
- Fixing where the error is thrown instead of where the bad value originates → trace the value back to its source.
- Changing several things at once → change one thing per test so the effect is attributable.
- Trusting an assumption about versions or config → print the actual value.
- Leaving debug output in → grep the diff before finishing.
- Declaring success because the error message changed → confirm the expected behavior, not just no error.
