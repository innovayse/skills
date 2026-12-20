# Writing the PR title and body

Open this file at Procedure steps 7-8, when filling a template, or when updating an existing PR.

## Title
- Imperative, 70 characters or fewer, no trailing period.
- Names the outcome, not the activity.
- Matches the repo convention. Check `git log --oneline -10` and `gh pr list --state merged -L 5`. If merged PR titles use `type(scope): subject`, do the same.
- Single commit on the branch: the commit subject is usually a correct title.
- Several commits: write one title that covers the whole change; do not list all commits.

Good: `Add retry with backoff to webhook sender`, `fix(billing): round tax per line item`.
Bad: `Updates`, `WIP changes`, `Fix bug` (which bug?), `Fixes #123` (title is not a link).

## Body sections
| Section | Content | Common failure |
|---|---|---|
| Summary | Why the change exists, in 1-3 bullets. A reviewer should know the goal before reading code. | Restating the diff line by line |
| Changes | Key files or areas, grouped by purpose. Skip trivial edits. | Listing every file |
| Testing | Exact commands run and their result; manual steps and what was seen. "Not run: <reason>" when untested. | Claiming tests passed without running them |
| Notes | Migrations, new env vars, breaking changes, deploy order, known gaps, follow-ups. | Burying a breaking change |

Add a "Screenshots" section for visible UI changes (before and after) only if you have real images; otherwise omit it.

## Filling a repository template
1. Read the template fully. Keep its headings and order.
2. Fill every section. If a section does not apply, write `N/A` plus a few words; never leave placeholder text or HTML comments.
3. Checklists: tick only items that are true. Leave others unticked and explain in Notes.
4. Run `scripts/check-pr-body.sh -t "<title>" -f <body file>` before creating or editing. Fix every PROBLEM line.

## Issue linking
- `Closes #12` / `Fixes #12` closes the issue on merge into the default branch. Use it only when the PR fully resolves it.
- Partial work: `Refs #12`.
- GitLab: `Closes #12` works in the description; cross-project: `Closes group/project#12`.
- Do not link private tracker URLs if the repository is public.

## Draft or ready
Open as draft when: the user said so, work is incomplete, CI is known failing, or open questions remain. State what is missing in Notes.

## Updating an existing PR
- Re-read the whole branch diff first; the body must describe the PR now, not the first push.
- GitHub: `gh pr edit <n> --title "<title>" --body-file <file>`.
- GitLab: `glab mr update <n> --title "<title>" --description "$(cat <file>)"`.
- New commits pushed to the branch update the PR automatically; only the text needs editing.

## Example body
```
## Summary
- Webhook deliveries failed permanently on a single timeout; they now retry.
- Keeps the 5 second per-attempt timeout.

## Changes
- `src/webhooks/sender.ts`: retry up to 5 times with exponential backoff and jitter.
- `src/config.ts`: new `WEBHOOK_MAX_RETRIES` setting, default 5.

## Testing
- `npm run lint`: pass.
- `npm run build`: pass.
- Manual: pointed the sender at a local server that drops the first 2 requests; the third succeeded.

## Notes
- New optional env var `WEBHOOK_MAX_RETRIES`; no migration needed.
```
