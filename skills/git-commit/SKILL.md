---
name: git-commit
description: Stage and commit working-tree changes with a clear message that matches repo style. Use when the user says "commit", "save my work", "write a commit message", or "commit this". Not for opening PRs (pull-request) or resolving conflicts (merge-conflicts).
---

# Git Commit

Outcome: one or more focused commits containing only intended files, with messages matching the repository's convention, and nothing pushed unless asked.

## Inputs to collect
Run these first, in parallel:
- `git status --short` and `git branch --show-current`
- `git diff --stat` and `git diff --cached --stat`
- `git log --oneline -10` (detect message style: Conventional Commits, ticket prefix, plain)
- `git config user.name` and `git config user.email`
To collect all of the above in one call, run `scripts/repo-context.sh`. It prints branch, status, identity, a guess of the message style, and any ticket key found in the branch name.
Ask the user only if: the diff mixes clearly unrelated work and the split is ambiguous, or a ticket/issue number is required by the log style and not derivable from the branch name.

## Procedure
1. Read the full diff of what will be committed (`git diff`, `git diff --cached`). Read untracked files that look intended.
2. Scan changed files for secrets (`.env*`, `*.pem`, `id_rsa*`, `credentials*`, tokens, API keys in diff). Run `scripts/scan-staged.sh -a` (add `-a` before staging to cover unstaged and untracked files). Exit 1 → exclude the flagged file, warn the user, and continue with the rest. Re-run `scripts/scan-staged.sh` (no flag) after step 6; it must exit 0 before you commit.
3. Exclude generated or junk files (build output, `node_modules`, `.DS_Store`, logs, lockfile churn not related to the change). If they are untracked and not ignored → mention that `.gitignore` needs an entry; do not edit it unless asked.
4. If the diff holds more than one logical change → split into separate commits, grouped by purpose (feature, fix, refactor, docs, config). For ordering rules, lockfile pairing and hook-failure recovery, read `references/split-and-staging.md`.
5. Stage by explicit path: `git add <path> ...`. Use `git add -p` for partial files. Never `git add -A` or `git add .` when unrelated files are modified.
6. Verify the staged set: `git diff --cached --stat`. Remove stray files with `git restore --staged <path>`.
7. Write the message (for the type table, scope reuse, body structure and good/bad examples, read `references/message-style.md`):
   - Subject: imperative mood, <= 72 chars, no trailing period, e.g. `Fix login redirect loop`.
   - If the log uses Conventional Commits → `type(scope): subject` (feat, fix, refactor, docs, test, chore, perf, build, ci).
   - Body only when the why is not obvious: what changed and why, wrapped at 72, blank line after subject.
8. Commit with a heredoc so newlines survive: `git commit -F - <<'MSG'` ... `MSG`.
9. If a pre-commit hook fails → read the error, fix the cause, re-stage, create a NEW commit. Never `--no-verify`, never `--amend` to retry.
10. Repeat steps 5-9 for each remaining logical change.
11. Do not push. Push only if the user explicitly asked; then `git push` (add `-u origin <branch>` when no upstream exists).

## Verification
- `git status --short` shows no intended file left uncommitted.
- `git log --oneline -n <commits made>` shows the new commits with correct subjects.
- `git show --stat HEAD` lists only expected files.
- No secret patterns: `git show HEAD | grep -iE 'api[_-]?key|secret|token|password|BEGIN .*PRIVATE'` returns nothing relevant.

## Output
```
Committed <n> commit(s) on <branch>:
<short-sha> <subject>
...
Files: <count> changed
Left uncommitted: <paths or "none"> (<reason>)
Pushed: no
```

## Rules
- NEVER commit secrets, keys, tokens or credential files.
- NEVER use `--no-verify`, `--amend`, `reset --hard`, rebase or force-push unless the user asks.
- NEVER push unless asked.
- NEVER mention AI tools or vendors in the message unless the user asks.
- Use the configured git identity; do not override `user.name`/`user.email`.
- Do not claim a commit succeeded without running the verification commands.
- Keep the diff minimal: no unrelated reformatting added to the commit.

## Common mistakes
- Running `git add -A` and sweeping in unrelated files → stage by path.
- Subject in past tense or over 72 chars → rewrite imperative and short.
- One giant commit for several changes → split by logical unit.
- Retrying a failed hook with `--amend` → the commit never happened; fix and commit anew.
- Ignoring repo message style → read `git log` first and match it.
- Committing on `main`/`master` when the user works on feature branches → check the branch name and ask if unclear.
