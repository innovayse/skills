# Commit message style

Open this file when writing the message (Procedure step 7) or when the repo style is unclear.

## Detect the style
Run `scripts/repo-context.sh`; its "style guess" line reads the last 20 subjects.
Match the repository, not your preference. Order of authority:
1. A rule file: `CONTRIBUTING.md`, `.gitmessage`, `commitlint.config.*`, `.commitlintrc*`, `AGENTS.md`.
2. The majority style of the last 20 commits.
3. The defaults below.

## Subject line
| Property | Rule |
|---|---|
| Mood | Imperative: "Add", "Fix", "Remove". Not "Added", "Fixes", "Adding". |
| Length | 72 characters or fewer; aim for 50. |
| Ending | No trailing period. |
| Content | Names the effect on the codebase, not the activity ("Fix crash on empty cart", not "Work on cart"). |
| Capitalization | Follow the log. Conventional Commits uses lowercase after the colon. |

## Conventional Commits
Format: `type(scope): subject`. Scope is optional. `!` before the colon marks a breaking change.

| Type | Use for |
|---|---|
| feat | New user-visible capability |
| fix | Bug fix |
| refactor | Behavior-preserving restructure |
| perf | Performance improvement |
| docs | Documentation only |
| test | Test-only changes (only when the user asked for test work) |
| build | Build system, dependencies, packaging |
| ci | CI configuration |
| chore | Maintenance that fits nowhere else |
| revert | Reverting a prior change |

Breaking change: add `!` and a footer line `BREAKING CHANGE: <what breaks and how to migrate>`.
Scope: the directory, package, or module name used in earlier history. List existing scopes with
`git log --format=%s | grep -oE '\([^)]+\)' | sort | uniq -c | sort -rn | head` and reuse them.

## Ticket-prefixed logs
If subjects look like `ABC-123: Fix login`, take the key from the branch name (`feature/ABC-123-login`).
`scripts/repo-context.sh` prints a ticket key found in the branch name. If none is derivable, ask the user once.

## Body
Write a body only when the reason is not visible from the diff. Structure:
- Blank line after the subject.
- Wrap at 72 columns.
- Paragraph 1: the problem or motivation.
- Paragraph 2: the approach, and rejected alternatives if relevant.
- Footers last: `Closes #12`, `Refs ABC-123`, `BREAKING CHANGE: ...`.

## Examples
Good:
```
fix(auth): stop redirect loop when session cookie is expired

The middleware redirected to /login, and /login redirected back when
it saw the stale cookie. Clear the cookie before redirecting.

Closes #212
```
```
Add retry with backoff to the webhook sender
```
Bad, with the reason:
- `fixed stuff` : no effect named, past tense.
- `Update files` : says nothing; read the diff and name the change.
- `feat: Add login page.` : trailing period; capital letter after the colon breaks the usual lowercase convention.
- `WIP` : do not record unfinished work under a vague label unless the user asked for a WIP entry.
- A subject that lists three unrelated changes : split into three commits.

## Heredoc pattern
```
git commit -F - <<'MSG'
fix(api): return 404 for unknown order id

The handler threw a 500 on a missing row. Map the not-found error to 404.
MSG
```
Single-quote the `MSG` delimiter so `$`, backticks and `!` in the text are not expanded.
