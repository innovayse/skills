# Release flow, approval gates and recovery

Open this file before step 9 (record and tag), at the approval gate (step 11), and whenever a step fails.

## Command sequence
Replace `X.Y.Z` and the `v` prefix to match existing tags.
```
git fetch --tags
git pull --ff-only
# build and lint pass; edit CHANGELOG.md and version files; refresh lockfiles
git add CHANGELOG.md package.json package-lock.json      # only the files that changed
git diff --cached --stat                                   # must list only version and changelog files
git commit -m "release: vX.Y.Z"
git tag -a vX.Y.Z -m "vX.Y.Z"
git show vX.Y.Z --stat                                     # review
# STOP: show the user the entry, commit and tag; wait for approval
git push origin <branch>
git push origin vX.Y.Z
gh release create vX.Y.Z --title "vX.Y.Z" --notes-file <file>
```
Push the tag by name, not `--tags`, so unrelated local tags do not leak.

## Pre-flight checklist
- Branch is the release branch and `git status --porcelain` is empty.
- `git pull --ff-only` succeeds (no divergence).
- Build and lint pass (see stack table below).
- `git rev-parse -q --verify refs/tags/vX.Y.Z` prints nothing.
- New version is greater than the last tag: `git tag --sort=-v:refname | head -3`.
- No unreleased dependency on a local path or a git branch in the manifests.
- `scripts/version-sync.py -e X.Y.Z` exits 0 after the bump.

## Build and lint by stack
| Stack | Commands |
|---|---|
| npm / pnpm / yarn | the `build` and `lint` scripts from package.json |
| composer | `composer validate --strict`, project static analysis if configured |
| python | `python3 -m build` or `poetry build`, project linter |
| go | `go build ./...`, `go vet ./...` |
| cargo | `cargo build --release`, `cargo clippy` if configured |
| dotnet | `dotnet build -c Release` |
Do not edit tests to make a release pass; report failures and stop.

## Approval gate
Before any push or publish, present exactly:
1. The changelog entry.
2. `git show --stat HEAD` summary (files in the release commit).
3. The tag name and what it points to.
4. The commands you will run next.
Proceed only after an explicit yes. A yes to "cut a release" is not a yes to push; ask again at this gate unless the user already said "and publish".

## Hotfix and release branches
- Hotfix: branch from the released tag, fix, bump patch, tag from that branch, then merge back to the main line per project rules.
- Release branch flow (`release/x.y`): tag on the release branch, then merge the branch back; follow documented project rules over this default.
- Monorepo with per-package tags (`pkg@1.2.0`): follow the existing tag pattern and release only the packages whose paths changed (`git diff <tag>..HEAD --stat -- packages/<pkg>`).

## Recovery
| Problem | Action |
|---|---|
| Wrong version in the release commit, not pushed | Ask approval, then `git tag -d vX.Y.Z`, `git reset --soft HEAD~1`, fix, redo. Local only. |
| Tag created before the commit | Delete the local tag (not pushed), commit, tag again. |
| Tag already pushed, content wrong | Never move or delete it. Fix forward in vX.Y.(Z+1) and note it in the changelog. |
| Push of the branch rejected | Report. Fetch and re-check; do not force-push. |
| `gh release create` fails: tag missing | Push the tag first, then retry. |
| Changelog entry wrong after push | Edit the entry in a follow-up change; update release notes with `gh release edit vX.Y.Z --notes-file <file>`. |
| Hook rejects the release commit | Fix the cause and create a fresh commit; no `--no-verify`. |

## Report template for the approval step
```
Release: v1.4.0 (minor) from v1.3.2
Commits included: 18
Files changed: CHANGELOG.md, package.json, package-lock.json
Tag: v1.4.0 (created locally)
Next: awaiting approval to push branch main and tag v1.4.0
```
