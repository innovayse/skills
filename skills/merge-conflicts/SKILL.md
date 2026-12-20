---
name: merge-conflicts
description: Resolves git merge, rebase, cherry-pick, stash-pop and pull conflicts without losing either side's work. Use when git reports CONFLICT, shows conflict markers, or says "fix merge conflicts". Not for CI failures (fix-ci) or opening PRs (pull-request).
---

# Merge Conflicts

Every conflicted file is resolved to a result that keeps the intent of both sides, builds cleanly, and the merge/rebase is completed.

## Inputs to collect
- Run `git status` and identify the operation: merge, rebase, cherry-pick, or stash pop (look for "rebase in progress", "All conflicts fixed but you are still merging").
- Run `git diff --name-only --diff-filter=U` to list conflicted files.
- Run `git log --oneline --left-right --merge -20` to see commits from each side.
- Detect the stack: `ls package.json pnpm-lock.yaml yarn.lock package-lock.json composer.json composer.lock go.mod Cargo.toml pyproject.toml poetry.lock 2>/dev/null`.
- Run `scripts/conflict-status.sh` to get all of the above in one report: operation, conflict kind per file (both modified, deleted by us/them), hunk counts, lockfiles to regenerate, detected stack. Exit code 1 means conflicts remain.
- Ask the user only if the two sides change the same behavior in incompatible ways and the code does not show which one wins.

## Procedure
1. Enable base context for this session: `git config merge.conflictstyle diff3` (or `zdiff3`).
2. Split the files: lockfiles and generated files (`*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `dist/`, `*.min.*`) go to step 7; everything else continues here.
3. For each source file, read the whole file, then read what each side changed: `git log -p --merge -- <file>` and `git diff --diff-filter=U -- <file>`.
4. For the hunk classification table, worked examples and the list of semantic breaks to check, read `references/resolution-patterns.md`. Classify each hunk: only one side changed it → take that side; both changed different lines → keep both; both changed the same lines → write a combined version that satisfies both intents.
5. Edit the file to the final content and delete every marker line (`<<<<<<<`, `|||||||`, `=======`, `>>>>>>>`).
6. If one side deleted or renamed a file the other side edited → apply the edit to the new location, or keep the deletion only if the edit is obsolete; state which in the report.
7. Regenerate lockfiles with the tool, never by hand (full table and procedure in `references/operations-and-lockfiles.md`):
   - npm: `npm install --package-lock-only`; pnpm: `pnpm install --lockfile-only`; yarn: `yarn install`
   - composer: `composer update --lock`; poetry: `poetry lock`; cargo: `cargo update -w`; go: `go mod tidy`
   - If the manifest itself conflicted, resolve it first.
8. Check for leftovers: run `scripts/check-markers.sh`. It must print `clean` and exit 0. (Manual equivalent: `git grep -nE '^(<<<<<<<|>>>>>>>|\|\|\|\|\|\|\|)'`.)
9. Stage each resolved file: `git add <file>`.
10. Continue the operation:
   - merge → `git commit --no-edit`
   - rebase → `git rebase --continue` (repeat steps 1-10 for each new stop)
   - cherry-pick → `git cherry-pick --continue`
   - stash pop → `git reset` then `git stash drop` after verifying the result
11. For stuck operations, editor prompts and recovery via reflog, read `references/operations-and-lockfiles.md`. If the conflict cannot be understood → run the matching `--abort` (`git merge --abort`, `git rebase --abort`, `git cherry-pick --abort`) and report why.

## Verification
- `git status` shows no unmerged paths and no operation in progress.
- `scripts/check-markers.sh` exits 0 (no markers, no unmerged paths); `scripts/conflict-status.sh` reports no unmerged paths.
- Run the project build and lint (`npm run build`, `composer validate`, `go build ./...`, `cargo check`, as detected); exit code 0.
- `git diff ORIG_HEAD --stat` (merge) or `git range-diff` (rebase) shows no unintended file drops.
- Run existing tests only to report their result; do not edit tests.

## Output
```
Operation: <merge|rebase|cherry-pick> <source> into <target>
Conflicted files: <N>
- <file>: <kept both | took ours | took theirs | combined> - <one-line reason>
Regenerated: <lockfiles or none>
Checks: <build/lint commands and result>
Status: <completed | aborted - reason>
```

## Rules
- NEVER run `checkout --ours/--theirs` or `-X ours/theirs` on a whole file without reading both sides first.
- NEVER leave markers, and never commit a file that does not build.
- NEVER push, force-push, or reset --hard as part of resolving; ask first.
- NEVER hand-edit lockfiles or generated files.
- NEVER mix unrelated cleanups or formatting changes into the resolution.
- NEVER claim success without running the Verification commands.

## Common mistakes
- Picking one side to finish faster → combine both intents; if impossible, ask the user.
- Resolving only the conflict hunk and ignoring semantic breaks (renamed function, changed signature) → search for usages with `git grep` and build.
- Forgetting `git add` before `--continue` → stage every resolved file.
- Confusing ours/theirs during rebase (reversed) → read the diffs, not the labels.
- Hand-merging a lockfile → regenerate it from the resolved manifest.
