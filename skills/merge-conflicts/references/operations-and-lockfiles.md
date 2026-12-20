# Operations, lockfiles and recovery

Open this file at Procedure steps 7, 10 and 11, or when an operation is stuck.

## Which operation is running
`scripts/conflict-status.sh` prints it. Manual signs:
| Evidence | Operation |
|---|---|
| `.git/MERGE_HEAD` exists | merge |
| `.git/rebase-merge/` or `.git/rebase-apply/` exists | rebase |
| `.git/CHERRY_PICK_HEAD` exists | cherry-pick |
| `.git/REVERT_HEAD` exists | revert |
| Conflicts but none of the above, and `git stash list` is non-empty | stash pop or apply |

## Finish each operation
| Operation | After staging every resolved file |
|---|---|
| merge | `git commit --no-edit` (keeps the prepared merge message) |
| rebase | `git rebase --continue`; a new stop may appear, repeat the whole procedure for it |
| cherry-pick | `git cherry-pick --continue` |
| revert | `git revert --continue` |
| stash pop | the stash is kept on conflict; after verifying, `git reset` to unstage, then `git stash drop` |

If the editor opens for the merge message and you cannot interact, use `--no-edit`, or set `GIT_EDITOR=true` for that one command.

## Abort and recover
| Situation | Command |
|---|---|
| Abandon a merge | `git merge --abort` |
| Abandon a rebase | `git rebase --abort` |
| Abandon a cherry-pick | `git cherry-pick --abort` |
| Skip an already-applied commit during a rebase | `git rebase --skip` (confirm the commit's change is already present) |
| Undo a resolution of a single file and redo it | `git checkout --merge -- <file>` recreates the markers |
| Find lost work after a mistake | `git reflog` then inspect the commit; ask before resetting to it |
Aborting discards the resolution work so far. Do it only when the conflict cannot be understood, and report why.

## Lockfiles: regenerate, never hand-edit
First resolve the manifest (`package.json`, `composer.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`). Then regenerate from the resolved manifest.

| Stack | Manifest | Lockfile | Regenerate (no upgrades beyond the manifest) |
|---|---|---|---|
| npm | package.json | package-lock.json | `npm install --package-lock-only` |
| pnpm | package.json | pnpm-lock.yaml | `pnpm install --lockfile-only` |
| yarn (classic or berry) | package.json | yarn.lock | `yarn install` |
| composer | composer.json | composer.lock | `composer update --lock` (updates only the content-hash; if it complains, `composer update <vendor/pkg>` for the changed package) |
| poetry | pyproject.toml | poetry.lock | `poetry lock` (add `--no-update` on poetry < 2) |
| uv | pyproject.toml | uv.lock | `uv lock` |
| pip-tools | requirements.in | requirements.txt | `pip-compile requirements.in` |
| cargo | Cargo.toml | Cargo.lock | `cargo update -w` |
| go | go.mod | go.sum | `go mod tidy` |
| bundler | Gemfile | Gemfile.lock | `bundle lock` |
| dotnet | *.csproj | packages.lock.json | `dotnet restore --force-evaluate` |

Procedure for a conflicted lockfile:
1. Take the incoming version as a base only if the tool needs one: `git checkout --theirs -- <lockfile>` is acceptable here because the file is replaced by regeneration. Do not read or edit its contents.
2. Run the regenerate command.
3. `git add <lockfile>`.
4. Diff the lockfile against the base side; only the dependencies changed by the two branches should differ.

## Generated and build files
`dist/`, `build/`, `*.min.*`, compiled assets, generated API clients, snapshots of generated schemas: rebuild with the project command (`npm run build`, `make generate`, `cargo build`) after resolving sources. If they should not be tracked at all, report it rather than fixing history.

## Rebase specifics
- During `rebase`, resolve each commit in isolation; the tree after each step should build when practical, but only the final tree must build.
- A later commit may re-conflict on the same lines; this is normal. `git config rerere.enabled true` records resolutions for reuse; mention it, do not enable it globally without being asked.
- Compare before and after with `git range-diff <old-base>..<old-tip> <new-base>..<new-tip>` to confirm no commit lost content.
- Rewriting history means a later push needs force; never do that without explicit user approval.

## Post-resolution checks by stack
| Stack | Commands |
|---|---|
| Node | `npm run build`, `npm run lint` (use the scripts defined in package.json) |
| PHP | `composer validate`, `php -l` on changed files, project static analysis if configured |
| Python | `python3 -m compileall -q .` on changed packages, project linter |
| Go | `go build ./...`, `go vet ./...` |
| Rust | `cargo check` |
| .NET | `dotnet build` |
Run tests only to report results; never edit test files to make them pass.
