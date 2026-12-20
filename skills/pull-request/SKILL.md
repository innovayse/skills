---
name: pull-request
description: Create a pull request (GitHub via gh, or GitLab via glab) with a clear title and structured description from the branch diff. Use when the user says "open a PR", "create pull request", "push and make a PR", or "update the PR description". Not for committing (git-commit) or reviewing (code-review).
---

# Pull Request

Outcome: the branch is pushed and a PR exists against the correct base branch, with an accurate title, summary and test notes, and its URL is reported.

## Inputs to collect
Run first:
- `git branch --show-current`, `git status --short`
- `git remote -v` (host: github.com → `gh`, gitlab → `glab`)
- `gh pr list --head "$(git branch --show-current)"` (does a PR already exist?)
- Base branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`; also check CONTRIBUTING/README for a develop-style flow.
- `git log --oneline <base>..HEAD` and `git diff --stat <base>...HEAD`
- PR template: `ls .github/pull_request_template.md .github/PULL_REQUEST_TEMPLATE* 2>/dev/null`
To gather all of this in one call, run `scripts/pr-context.sh` (add `-b <base>` to override the guess). It prints host, base guess with a warning when `develop` exists, uncommitted changes, commits, changed files, template path and any existing PR.
For non-GitHub hosts, a missing or unauthenticated CLI, or an unclear base branch, read `references/host-commands.md`.
Ask the user only if: the base branch is ambiguous (e.g. both `develop` and `main` exist and docs do not say), or the working tree has uncommitted changes that may belong in the PR.

## Procedure
1. If on the base branch (`main`/`master`/`develop`) → stop and create or ask for a feature branch; never open a PR from the base.
2. If uncommitted changes exist → ask whether to commit them first (use the git-commit skill); do not include them silently.
3. Fetch and check divergence: `git fetch origin`, then `git log --oneline HEAD..origin/<base>`. If base moved and conflicts are likely → tell the user; use merge-conflicts skill only when asked.
4. Read the whole diff: `git diff <base>...HEAD`. Read commit messages. Understand the change before writing.
5. Push: `git push -u origin HEAD`. If rejected as non-fast-forward → report; do not force-push.
6. If a PR already exists → update it with `gh pr edit <n> --title ... --body-file ...` instead of creating another.
7. For title wording, section content, issue linking and an example, read `references/pr-writing.md`. Write the title: imperative, <= 70 chars, follows repo convention (Conventional Commits if the log uses it).
8. Write the body to a temp file. If a template exists → fill every section. Otherwise copy `assets/pr-body-template.md` and use its sections: Summary (what and why, 1-3 bullets), Changes (key files/areas), Testing (exact commands run and results, or "not run" with reason), Notes (migrations, env vars, breaking changes, follow-ups). Link issues with `Closes #<n>` only when true.
9. Lint the text: `scripts/check-pr-body.sh -t "<title>" -f <file>` must print `ok` (fix every PROBLEM line first).
10. Create: `gh pr create --base <base> --title "<title>" --body-file <file>`. Add `--draft` if the user said draft or work is incomplete. Add reviewers/labels only if the user named them.
11. Print the URL returned by the command.

## Verification
- `gh pr view --json url,baseRefName,headRefName,title,state` returns the expected base, head and state.
- `gh pr diff --name-only` lists only intended files.
- `git status -sb` shows the branch is up to date with its upstream.

## Output
```
PR: <url>
Base <- Head: <base> <- <branch>
Title: <title>
Status: <open|draft>
Included: <n> commits, <n> files
Testing noted: <summary>
Open items: <none or list>
```

## Rules
- NEVER force-push or push to the base branch.
- NEVER merge the PR unless the user asks.
- NEVER invent test results; state only what was run.
- NEVER include secrets, internal URLs or tokens in the body.
- Do not mention AI tools or vendors in title or body unless asked.
- If `gh` is missing or unauthenticated (`gh auth status` fails) → report it and give the compare URL; do not guess credentials.
- Keep the diff minimal: do not add commits just to open the PR.

## Common mistakes
- Targeting `main` when the project merges into `develop` → check docs and recent merged PRs (`gh pr list --state merged -L 5`).
- Body written from commit titles only → read the actual diff.
- Creating a duplicate PR → check for an existing one first.
- Multi-line body passed inline with broken quoting → use `--body-file`.
- Claiming tests passed without running them → write "not run".
- Leaving the template placeholders unfilled → fill or delete each section.
