# Host commands and base-branch rules

Open this file when the host is not GitHub, a CLI is missing or unauthenticated, or the base branch is unclear.

## Choosing the base branch
Check in this order and stop at the first clear answer:
1. The user named it.
2. `CONTRIBUTING.md`, `README.md`, `docs/` mention a flow ("PRs target develop").
3. Recently merged PRs: `gh pr list --state merged -L 5 --json baseRefName -q '.[].baseRefName'`. GitLab: `glab mr list --merged -P 5`.
4. A `develop` branch exists on the remote and receives merges: base is `develop`.
5. Otherwise the default branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`.
If steps 2-4 disagree, ask the user. Run `scripts/pr-context.sh` for a base guess and a warning when `develop` exists.

Release or hotfix branches (`release/*`, `hotfix/*`) usually target `main` and are back-merged afterwards; confirm with the user.

## GitHub (gh)
| Task | Command |
|---|---|
| Auth check | `gh auth status` |
| Existing PR for branch | `gh pr list --head "$(git branch --show-current)" --state all` |
| Create | `gh pr create --base <base> --title "<title>" --body-file <file>` |
| Create as draft | add `--draft` |
| Reviewers, labels | `--reviewer a,b --label bug` (only if the user named them) |
| Edit | `gh pr edit <n> --title "<title>" --body-file <file>` |
| Mark ready | `gh pr ready <n>` |
| Inspect | `gh pr view <n> --json url,baseRefName,headRefName,title,state,isDraft` |
| Changed files | `gh pr diff <n> --name-only` |
| Checks | `gh pr checks <n>` |

## GitLab (glab)
| Task | Command |
|---|---|
| Auth check | `glab auth status` |
| Existing MR | `glab mr list --source-branch "$(git branch --show-current)"` |
| Create | `glab mr create --target-branch <base> --title "<title>" --description "$(cat <file>)" --yes` |
| Draft | add `--draft` |
| View | `glab mr view <n>` |
| Update | `glab mr update <n> --title "<title>" --description "$(cat <file>)"` |

## Bitbucket, Azure DevOps, other
No CLI is assumed. Push the branch, then give the user the compare or new-PR URL:
- Bitbucket: `https://bitbucket.org/<workspace>/<repo>/pull-requests/new?source=<branch>&dest=<base>`
- Azure DevOps: `https://dev.azure.com/<org>/<project>/_git/<repo>/pullrequestcreate?sourceRef=<branch>&targetRef=<base>`
Provide the title and body text in the reply so the user can paste it.

## No CLI or not authenticated
1. Report the exact failing command and its message.
2. Push the branch if the user asked for that.
3. Give the compare URL, e.g. GitHub: `https://github.com/<owner>/<repo>/compare/<base>...<branch>?expand=1`.
4. Provide the title and body file content for pasting. Do not ask for tokens.

## Push problems
| Symptom | Action |
|---|---|
| `rejected ... non-fast-forward` | Remote has commits you lack. Report; do not force-push. Offer to fetch and merge or rebase, only if asked. |
| `no upstream branch` | Use `git push -u origin HEAD`. |
| `protected branch` | Branch name collides with a protected pattern; report and propose a new branch name. |
| Hook rejected the push | Read the message; fix the cause; do not bypass. |
| Large file rejected | Remove the file from history only with user approval; report which commit added it. |

## Fork workflow
If `origin` is a fork and `upstream` is the source: push to `origin`, open the PR against `upstream`: `gh pr create --repo <upstream-owner>/<repo> --base <base> --head <fork-owner>:<branch> ...`.
