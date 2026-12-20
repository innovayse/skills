# Splitting and staging

Open this file when the diff holds more than one logical change (Procedure steps 4-6) or when a hook fails.

## Decide whether to split
Split when the diff contains two or more of: feature code, bug fix, refactor, formatting-only change, dependency bump, config change, docs. One commit per purpose. Order the commits so each builds on its own:
1. Refactors and renames that enable the change.
2. The change itself.
3. Docs and config that describe it.

Keep together: code and the config it needs; a rename and all its call sites; a manifest and its lockfile.
Dependency bumps go in their own commit unless the feature requires them.

## Staging commands
| Goal | Command |
|---|---|
| Stage named files | `git add path/a path/b` |
| Stage part of a file | `git add -p path` (interactive: `y`, `n`, `s` to split, `e` to edit) |
| Stage a directory | `git add dir/` after reviewing `git status --short dir/` |
| Unstage a file | `git restore --staged path` |
| Unstage everything | `git restore --staged .` |
| Review what will be recorded | `git diff --cached` |
| Review what will be left behind | `git diff` |
| Stage a deletion | `git rm path` (or `git add path` on the deleted path) |

`git add -p` is interactive and may be unavailable in a non-interactive session. Then split by whole files. If one file mixes two changes, ask the user, or record the file with the dominant change and say so in the report.

## Files that must not be staged
- Anything `scripts/scan-staged.sh` flags. Run it after staging and before recording; exit 1 means stop and fix.
- Local config: `.env`, `.env.local`, IDE folders, `*.local.*`.
- Build output and caches: `dist/`, `build/`, `.next/`, `node_modules/`, `__pycache__/`, `target/`.
- OS junk: `.DS_Store`, `Thumbs.db`.
If such files are untracked and not ignored, report that `.gitignore` needs an entry; do not edit it unless asked.
If such files are already tracked and modified, leave them unstaged and say why.

## Lockfiles by stack
Stage a lockfile only when its manifest changed in the same commit, or the user asked for a dependency update.

| Stack | Manifest | Lockfile |
|---|---|---|
| npm | package.json | package-lock.json |
| pnpm | package.json | pnpm-lock.yaml |
| yarn | package.json | yarn.lock |
| composer | composer.json | composer.lock |
| poetry / uv | pyproject.toml | poetry.lock / uv.lock |
| go | go.mod | go.sum |
| cargo | Cargo.toml | Cargo.lock |
| dotnet | *.csproj | packages.lock.json |

## When a hook fails
1. Read the hook output to the end; the first error is often not the cause.
2. Fix the cause in the working tree (formatter, linter, type error). If the hook auto-fixed files, `git add` them.
3. Run `git commit` again with the same message. The failed attempt created nothing, so `--amend` would rewrite the previous commit by mistake.
4. If the hook fails on files you did not touch, report it; do not bypass with `--no-verify`.

## Empty or odd results
- "nothing to commit": confirm with `git status`; the changes may be ignored or already recorded (`git log -1 --stat`).
- A file shows as both staged and modified: it changed after `git add`; decide which version is intended and re-add.
- Detached HEAD: report it and ask before recording; work there is easy to lose.
