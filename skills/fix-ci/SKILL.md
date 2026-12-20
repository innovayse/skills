---
name: fix-ci
description: Diagnose and fix a failing CI pipeline by reading job logs, reproducing locally and correcting the root cause. Use when a build, check, workflow or pipeline is red or "CI failed". Not for general bugs (debugging) or merge conflicts (merge-conflicts).
---

# Fix CI

Get the failing pipeline green by fixing the real cause, proven by the same commands CI runs locally.

## Inputs to collect
- Failing run: PR number, branch, or run URL. Run `git branch --show-current` and `git status --short`.
- CI config: run `scripts/ci-commands.py` to list every job's run commands, runtime versions and env names. Then read the failing workflow file itself.
- List runs: `gh run list --branch <branch> --limit 5` (GitHub) or the host's CLI.
- Ask the user only if the log is inaccessible and no run reference exists.

## Procedure
1. Fetch the failed job log: `gh run view <run-id> --log-failed` (more commands, large-log handling and other hosts: `references/gh-commands.md`). Read from the first error in the failing step, not the last line.
2. Classify the failure (signature table and per-stack clean-install commands: `references/failure-triage.md`):
   - Build/compile/type error → reproduce with the build command.
   - Lint/format → run the project's linter.
   - Test failure → run the failing test alone.
   - Dependency/install → compare lockfile and runtime versions.
   - Env/secret/permission/timeout → likely infra.
3. Extract the exact command from the workflow `run:` step and the runtime versions (node, php, python, go) from the config.
4. Run `scripts/detect-stack.sh` to see local runtime versions and the package manager, then reproduce locally with the same command and versions. For the "passes locally, fails in CI" checklist read `references/failure-triage.md`. If it passes locally → diff environment: versions, env vars, OS, cache, test order, timezone, network.
5. If the failure is flaky (passes on rerun) → find the nondeterminism (timing, shared state, ordering) and fix it; do not just rerun.
6. If infra/secret/permission issue you cannot change → stop and report exactly what must be changed and by whom.
7. Fix the root cause in code or config with the smallest diff.
8. Run the local reproduction again, then the neighboring checks (lint, types, build, tests).
9. If the task includes committing → commit and push only when the user asked, then watch: `gh run watch` or `gh pr checks`.

## Bundled files
- `scripts/ci-commands.py [dir] [--job name]` - run at the start and at step 3. Read-only.
- `scripts/detect-stack.sh [dir]` - run at step 4. Read-only.
- `references/failure-triage.md` - open at step 2, and at step 4 if local passes.
- `references/gh-commands.md` - open at step 1 and step 9.

## Verification
- The exact CI command now exits 0 locally.
- Lint, type-check and build commands from the workflow all exit 0.
- If pushed: `gh pr checks` shows the previously failing job passing.

## Output
```
Failing job: <workflow / job / step>
Cause: <one or two lines, file:line if code>
Fix: <what changed>
Verified: <local commands and exit codes; CI status if pushed>
Needs human: <secrets/permissions/infra items or "none">
```

## Rules
- MUST read the actual log before changing anything.
- NEVER disable, skip, or delete a failing test, job, or check to get green.
- NEVER loosen lint/type rules or add `continue-on-error` to hide a failure.
- NEVER edit or print secrets; report missing secrets by name only.
- NEVER force-push or rewrite history without asking.
- NEVER re-run CI repeatedly hoping it passes.
- Keep the diff scoped to the failure.

## Common mistakes
- Reading only the last log line → the first error is usually the cause; later lines are fallout.
- Fixing a test that is correct → check whether the code or the test is wrong against the intended behavior.
- Updating the lockfile with a different package manager version → use the version pinned in CI.
- Local pass assumed to equal CI pass → match runtime versions and clean install (`npm ci`, `composer install`).
- Pinning a version to dodge an error without understanding it → find what changed upstream.
