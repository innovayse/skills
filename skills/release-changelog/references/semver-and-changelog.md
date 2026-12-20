# Semver and changelog rules

Open this file at Procedure steps 3-8: choosing the bump, writing the entry, updating links.

## Choosing the bump
| Signal in commits or diff | Bump (>= 1.0.0) | Bump (0.x) |
|---|---|---|
| `feat!:`, `BREAKING CHANGE:` footer, removed or renamed public function, route, CLI flag, config key, DB column consumers rely on | major | minor |
| `feat:`, new public capability, new optional parameter, new endpoint | minor | patch |
| `fix:`, `perf:`, internal-only refactor with user-visible fix, dependency patch bump | patch | patch |
| Only `docs`, `ci`, `chore`, `test`, `style` | no release unless the user insists; then patch | patch |
Highest signal wins. `scripts/release-context.sh` prints a suggestion; verify it against the diff. A commit that is not marked breaking can still be breaking: check `git diff <last-tag>..HEAD --name-status --diff-filter=DR` and changed public signatures.

Pre-release versions: `1.2.0-rc.1`, `1.2.0-beta.2`. Ordering: `1.2.0-rc.1 < 1.2.0`. Tag them with the same prefix; GitHub release gets `--prerelease`.

Versions never go down and never reuse a published number. If a tag was pushed and is wrong, release the next patch.

## Entry format (Keep a Changelog)
```
## [1.4.0] - 2026-03-18

### Breaking
- Removed the `legacyAuth` option. Replace it with `auth.mode = "session"`.

### Added
- Webhook retries with exponential backoff (`WEBHOOK_MAX_RETRIES`).

### Changed
- The export endpoint streams results instead of buffering them.

### Fixed
- Login no longer loops when the session cookie has expired.

### Removed
- Dropped Node 16 support.

### Security
- Upgraded the XML parser to address a denial-of-service issue.
```
Rules:
- Date from `date +%F`, never guessed.
- Group order: Breaking, Added, Changed, Fixed, Removed, Security. Omit empty groups.
- One line per item, user-facing, present tense or imperative, consistent with existing entries.
- Merge several commits about one thing into one line.
- Each line must trace to a commit or diff. Reference issues or PRs only if earlier entries do: `(#123)`.
- Breaking items say what to change, not only what broke.
- Keep an `## [Unreleased]` section at the top if the file already has one; move its content into the new entry and leave it empty.
- Follow the file's existing heading style when it differs (for example `## 1.4.0 (2026-03-18)`).

## Rewriting commit subjects
| Commit subject | Changelog line |
|---|---|
| `fix(auth): stop redirect loop on expired cookie` | Fixed: Login no longer loops when the session cookie has expired. |
| `feat(api): add /v2/orders pagination` | Added: Pagination on `/v2/orders` via `page` and `per_page`. |
| `refactor: extract mailer` | Omit unless behavior or configuration changed. |
| `chore(deps): bump lodash` | Omit, unless it fixes a vulnerability: Security: Updated lodash to address CVE-... |
| `perf: cache rate table` | Changed: Rate lookups are cached, reducing response time. |

## Compare links
If the changelog ends with link references:
```
[Unreleased]: https://host/org/repo/compare/v1.4.0...HEAD
[1.4.0]: https://host/org/repo/compare/v1.3.2...v1.4.0
```
Update `[Unreleased]` to start from the new tag and add the new line above the previous version. First release: `[1.0.0]: https://host/org/repo/releases/tag/v1.0.0`.

## Release notes for the host
The GitHub or GitLab release body is the new entry without the version heading. Write it to a temp file; pass with `--notes-file`. Do not paste raw `git log` output.

## Version holders by stack
| Stack | Where the version lives | Refresh the lockfile |
|---|---|---|
| Node | `package.json` `version` | `npm install --package-lock-only` / `pnpm install --lockfile-only` / `yarn install` |
| PHP | `composer.json` `version` (often absent: the tag is the version) | `composer update --lock` if the manifest changed |
| Python | `pyproject.toml` `[project] version` or `[tool.poetry]`; `__version__` in a module | `poetry lock` / `uv lock` if applicable |
| Rust | `Cargo.toml` `[package] version` | `cargo update -w` |
| Go | tag only; module path suffix `/v2` for major >= 2 | `go mod tidy` |
| .NET | `<Version>` in `*.csproj` or `Directory.Build.props` | `dotnet restore` |
| Docker, Helm | image tag, `Chart.yaml` `version` and `appVersion` | none |
Run `scripts/version-sync.py` to list the holders it can detect; also check README badges and docs that print the version (`-s <old version>` finds them).
