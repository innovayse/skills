---
name: dependency-upgrade
description: Upgrade project dependencies safely: audit, update, fix breaking changes, verify. Use when asked to update packages, bump a major version, fix npm/composer/pip audit findings or remove unused deps. Not for code vulnerability review (security-review) or fix-ci.
---

# Dependency Upgrade

Selected dependencies are upgraded in small verified steps, breaking changes are fixed, and the lockfile, build and checks are green.

## Inputs to collect
0. Run `scripts/dep-status.sh .` (add `--run` to also execute the read-only `outdated` commands). It detects the manager, warns on mixed lockfiles, and prints the matching install, outdated and audit commands, runtime constraints and CI versions. Use its commands in the steps below. For a command in another manager or a variant, read `references/commands-by-manager.md`.
1. Detect the package manager from lockfiles: `ls package-lock.json pnpm-lock.yaml yarn.lock bun.lockb composer.lock poetry.lock uv.lock requirements*.txt go.sum Cargo.lock 2>/dev/null`.
2. Record the baseline: `git status --short` (must be clean or understood) and run the project build and tests once to know the starting state.
3. List outdated: `npm outdated` / `pnpm outdated` / `yarn outdated` / `composer outdated --direct` / `pip list --outdated` / `go list -u -m all` / `cargo outdated`.
4. List vulnerabilities: `npm audit` / `pnpm audit` / `composer audit` / `pip-audit` / `govulncheck ./...` / `cargo audit` (skip a tool that is not installed and say so).
5. Ask the user only if scope is unclear (all packages vs one, majors allowed or not) and the request did not say.

## Procedure
1. Create a working branch if on `main`/`develop`: `git switch -c chore/deps-<date>`.
2. Classify each outdated package: patch, minor, major; direct vs transitive; runtime vs dev.
3. Order work: security fixes first, then patch and minor together, then majors one at a time, framework core packages last and together with their plugins (e.g. react with react-dom, symfony components, eslint with its plugins).
4. For each major, follow `references/major-upgrade-playbook.md` (companion groups, codemods, triage, blocker table). In short: read the changelog or migration guide (`npm view <pkg> homepage repository.url`, or the repo CHANGELOG/releases) and list breaking changes that touch this codebase via `grep -rn "<imported api>" <src>`.
5. Upgrade with the manager, one group at a time: `npm install <pkg>@<version>`, `pnpm up <pkg>@<version>`, `composer require <pkg>:^<ver>` or `composer update <pkg> --with-dependencies`, `pip install -U <pkg>` then update the pinned file, `go get <mod>@<ver> && go mod tidy`, `cargo update -p <crate>`.
6. After each group run build, type check, lint and tests. If green → `git add` the manifest and lockfile and commit (`chore(deps): upgrade <pkg> to <ver>`) only when the user asked for commits.
7. If red → fix the code for the documented breaking change (smallest edit). If the fix is unclear or large → revert that group (`git checkout -- <manifest> <lockfile>` then reinstall) and report it as blocked with the error.
8. For audit findings, use the interpretation table in `references/commands-by-manager.md`. With no fix available: apply overrides/resolutions only for a patched transitive version; otherwise report the advisory and risk.
9. Remove unused dependencies only if confirmed: `npx depcheck` / `composer unused`-style tools plus `grep`; never remove on a guess.
10. Keep engine constraints consistent (`engines`, `php`, `python_requires`, CI runtime versions) when a dependency raises the minimum.

## Verification
- Fresh install from the lockfile works: `npm ci` / `pnpm install --frozen-lockfile` / `composer install` / `pip install -r` / `go build ./...` / `cargo build`.
- Build, type check, lint and tests pass and match or beat the baseline.
- Re-run the audit command; compare counts before and after.
- `git diff --stat` touches only manifests, lockfiles and necessary code fixes.

## Output
```
Upgraded: <pkg old -> new> (patch/minor/major) ...
Code changes for breaking changes: <files, what>
Blocked/skipped: <pkg, reason, error>
Audit: <before> -> <after> vulnerabilities
Verified: <commands and results>
Follow-ups: <majors deferred, runtime bumps needed>
```

## Rules
- NEVER run a blanket `npm update --force`, `npm audit fix --force`, or `composer update` across everything without reviewing the diff.
- NEVER edit a lockfile by hand.
- NEVER mix package managers; use the one that owns the existing lockfile.
- NEVER weaken, skip or delete tests or type checks to get green.
- NEVER claim an upgrade works without running the build and tests; report any check you could not run.
- Upgrade majors one at a time so a failure maps to one cause.
- Do not commit or push unless asked.

## Common mistakes
- Upgrading everything at once → group by risk and verify each group.
- Ignoring peer dependency warnings → resolve them; they predict runtime breakage.
- Bumping a package but not its companions (types, plugins, framework siblings) → upgrade them together.
- Skipping the changelog on a major → read it before editing code.
- Leaving the lockfile out of the change → always include it.
- Raising the language or runtime minimum silently → update CI and engine fields, and tell the user.
