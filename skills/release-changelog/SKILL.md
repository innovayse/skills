---
name: release-changelog
description: Prepares a release - semver bump, CHANGELOG entry, version updates, annotated tag and release notes. Use when asked to "cut a release", "bump version", "update the changelog", "tag vX.Y.Z" or publish a release. Not for single commits (git-commit) or PR text (pull-request).
---

# Release and Changelog

A verified version bump with a changelog entry, annotated tag and release notes is prepared, and pushed or published only after approval.

## Inputs to collect
- Run `git status --porcelain` (must be empty) and `git branch --show-current`.
- Run `git fetch --tags` then `git describe --tags --abbrev=0` for the last tag; none → treat as first release.
- Run `git log <last-tag>..HEAD --oneline --no-merges` and `git diff <last-tag>..HEAD --stat`.
- Read the existing `CHANGELOG.md` (format, heading style, link footers) and `git tag --sort=-v:refname | head -5` (tag prefix, such as `v`).
- Find version holders: `git grep -nE '"version"|^version *=|__version__' -- ':!*lock*' ':!node_modules'` and check `package.json`, `composer.json`, `pyproject.toml`, `Cargo.toml`.
- Run `scripts/release-context.sh` for the last tag, tag prefix, commits grouped by type, breaking-change signals and a suggested bump with the next version. Run `scripts/version-sync.py` to list every version holder it detects and whether they agree.
- Ask the user only if the release branch is unclear or the bump level is ambiguous (for example 0.x versions).

## Procedure
1. Confirm the branch is the release branch (main, or the project's documented one), clean, and up to date: `git pull --ff-only`.
2. Run the project build and lint; stop and report if they fail.
3. Read each commit since the last tag; ignore chore, ci, docs-only and refactor items unless user-visible.
4. Choose the bump (rules, 0.x and pre-release handling in `references/semver-and-changelog.md`): any breaking change (`!`, `BREAKING CHANGE`, removed or changed public API) → major; new feature → minor; fixes only → patch. For 0.x → breaking changes bump minor.
5. If the user gave a version → use it and verify it is greater than the last tag and the tag does not exist (`git rev-parse -q --verify refs/tags/vX.Y.Z` returns nothing).
6. Write the CHANGELOG entry (format, wording table and link footers in `references/semver-and-changelog.md`; no existing file → start from `assets/CHANGELOG-template.md`) at the top in the existing format; default `## [X.Y.Z] - YYYY-MM-DD` with groups Added, Changed, Fixed, Removed, Security. Omit empty groups.
7. Phrase each item in user-facing terms, one line, merging duplicates. Put breaking changes and migration steps first under a `### Breaking` heading.
8. Update the version in every holder found above. Refresh lockfiles with the tool (`npm install --package-lock-only`, `composer update --lock`, `cargo update -w`), never by hand. Update compare links in the changelog footer if the file uses them.
9. Run `scripts/version-sync.py -e X.Y.Z -s <old version>`; it must exit 0 with no STALE lines. Then record the change with message `release: vX.Y.Z` containing only version and changelog files.
10. Create the tag: `git tag -a vX.Y.Z -m "vX.Y.Z"`, matching the existing tag prefix.
11. Read `references/release-flow.md` for the approval gate, command sequence and recovery. Show the user the entry, the commit and the tag, then ask approval to push.
12. After approval: `git push origin <branch>` then `git push origin vX.Y.Z`.
13. If the host is GitHub and approved: `gh release create vX.Y.Z --title "vX.Y.Z" --notes-file <file with the changelog entry>`.

## Verification
- `git describe --tags --abbrev=0` equals the new tag and `git show vX.Y.Z --stat` shows the release commit.
- `git grep -n "<old version>"` finds no stale version in manifests or docs.
- The version is identical in every manifest; build passes after the bump.
- `git status --porcelain` is empty.
- After push: `git ls-remote --tags origin vX.Y.Z` returns the tag.

## Output
```
Release: vX.Y.Z (<major|minor|patch>) from vA.B.C
Commits included: <N>
Files changed: <list>
Changelog entry:
<entry text>
Tag: vX.Y.Z (<created locally | pushed>)
Next: <awaiting approval to push | published at URL>
```

## Rules
- NEVER push, tag remotely, or publish without explicit approval.
- NEVER move, delete or recreate a published tag; ship a new patch version.
- NEVER release from a dirty tree, a failing build, or an out-of-date branch.
- NEVER invent changelog items; every line must trace to a commit or diff.
- NEVER include secrets, internal ticket links to private systems, or AI-tool references in notes.
- Follow the project's existing changelog and tag conventions over the defaults here.

## Common mistakes
- Bumping only `package.json` → update every version holder and the lockfile.
- Copying raw commit subjects → rewrite as user-facing statements.
- Dating the entry with a guessed date → use `date +%F`.
- Tagging before the release commit exists → commit first, then tag that commit.
- Lightweight tag → use `git tag -a`.
