---
name: code-review
description: Review a diff, branch, PR or files for bugs, correctness and test gaps; report prioritized findings with file:line. Use when the user says "review this", "check my changes", "review PR #N". Not for security audits (security-review) or cleanups (refactor).
---

# Code Review

Outcome: a prioritized list of verified findings, each with location, impact and a concrete fix, plus a clear verdict. No code is changed unless asked.

## Inputs to collect
Determine the target, then read it:
- Uncommitted: `git diff` and `git diff --cached`
- Branch: `git diff <base>...HEAD`, `git log --oneline <base>..HEAD`
- PR: `gh pr view <n>` and `gh pr diff <n>`
- Paths: read the named files fully
Also read: project rules (`SONIK.md`, `AGENTS.md`, `CONTRIBUTING.md`, lint/format config), the PR description or commit messages (intent), and callers of changed functions (`grep -rn "<symbol>"`).
Ask the user only if the target is ambiguous or the intended behavior cannot be inferred from code, tests or description.

## Procedure
1. Run `scripts/change-scope.sh [base-ref]` for the change list, grouped files and risk flags (also `git diff --stat <range>`). Review every changed file; do not skip generated-looking code without checking it is generated.
2. State the intent of the change in one sentence. If the code does not match the intent → that is the top finding.
3. For each changed hunk, read the surrounding function and its callers. Open `references/checklist.md` and check, in order:
   - Correctness: logic errors, off-by-one, null/undefined, wrong conditions, async/await misuse, race conditions, resource leaks, error paths swallowed.
   - Data and contracts: changed signatures, API/DB schema compatibility, missing migrations, breaking changes.
   - Edge cases: empty input, large input, timezone/encoding, concurrency, failure of external calls.
   - Security basics: unvalidated input, injected queries, secrets in code (deep audit → security-review skill).
   - Performance: N+1 queries, loops over I/O, unbounded memory.
   - Tests: new behavior without tests, changed behavior with stale tests.
   - Style and maintainability: only what the repo's own lint rules or conventions require, plus clear naming and dead code.
4. Verify every suspected bug before reporting: trace the code path, grep the callers, or run the relevant command. Drop findings you cannot support with evidence.
5. Run `scripts/detect-checks.sh` to get the lint/typecheck/test commands for the stack, then run them on the changed scope and include failures.
6. Classify each finding: Blocker (breaks behavior or data), Major (likely bug or missing test for risky path), Minor (maintainability), Nit (style). Report Nits only in a short grouped list.
7. For each Blocker/Major write a concrete fix (see `references/review-examples.md` for the required specificity) (code snippet or exact change). Do not edit files unless the user asked to apply fixes.
8. Note what is good in one or two lines when it informs the verdict; skip praise otherwise.

## Bundled files
- `scripts/change-scope.sh [base-ref]`: run at step 1; lists changed files by kind (tests, migrations, manifests, config) and flags deletions, renames, missing tests, large diffs.
- `scripts/detect-checks.sh [dir]`: run at step 5; prints the stack's lint, typecheck, build and test commands. Read-only.
- `references/checklist.md`: open at step 3; per-area checks and severity guide with verdict rule.
- `references/review-examples.md`: open at step 7 and before writing Output; weak vs strong findings, evidence ladder, full sample.

## Verification
- Every finding cites an existing `path:line` (re-open the file to confirm line numbers).
- Every Blocker/Major has evidence: traced path, failing command output, or caller reference.
- Commands you ran are listed with their outcomes.

## Output
```
Review of: <target>
Intent: <one sentence>
Verdict: <approve | approve with comments | request changes>

Blockers
1. path:line - <problem> | Impact: <effect> | Fix: <change>
Major
...
Minor / Nits
...
Checks run: <command -> pass/fail>
Not reviewed: <anything skipped and why>
```

## Rules
- NEVER report a finding you did not verify against the code.
- NEVER modify files, post PR comments or approve/merge unless the user asks.
- NEVER pad the review: no findings means say so and give the verdict.
- Review the change, not pre-existing code, unless the change makes it worse.
- Keep findings specific: file, line, reason, fix.
- Do not mention AI tools or vendors in the review.

## Common mistakes
- Reviewing only the diff lines → read the full function and callers.
- Style nitpicks drowning real bugs → order by severity, group nits.
- Vague advice ("improve error handling") → state the exact failing case and fix.
- Reporting a bug from a guess → trace it or drop it.
- Missing the deleted code → check removed lines for lost behavior.
- Saying "tests pass" without running them → run or state "not run".
