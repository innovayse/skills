# CI failure triage

Open this file at step 2 of the procedure, after reading the first error in the failed log.

## Classify by log signature

| Log signature | Class | First local reproduction |
|---|---|---|
| `error TS####`, `cannot find module`, `SyntaxError`, `cannot find symbol`, `undefined reference` | Build / type | Run the workflow's build or typecheck command |
| `eslint`, `prettier --check`, `phpcs`, `ruff`, `flake8`, `gofmt`, `cargo fmt --check`, `Code style` | Lint / format | Run the linter on the files named; apply the project's auto-fix, review the diff |
| `FAIL`, `AssertionError`, `expected ... received`, `--- FAIL:`, `test result: FAILED` | Test | Run only the failing test, then its file, then the suite |
| `npm ERR!`, `ERESOLVE`, `Could not resolve`, `composer.lock is out of date`, `No matching distribution`, `go: updates to go.mod needed` | Dependency | Clean install with the CI package manager version |
| `ENOSPC`, `Killed`, `exit code 137`, `heap out of memory` | Resource | Reduce memory or parallelism; report runner limits |
| `Resource not accessible by integration`, `403`, `Permission denied`, `secret ... not set` | Permission / secret | Cannot fix in code; report names only |
| `timed out`, `ETIMEDOUT`, `ECONNRESET`, `rate limit` | Network / timeout | Check if a step downloads from an external host; add retry only for network fetches |
| `Process completed with exit code 1` with no other text | Hidden | Expand the step log; rerun the command with verbose flags |

## Reproduce with the CI environment

1. Run `scripts/ci-commands.py` to list each job's commands, runtime versions, and env vars.
2. Match runtime versions: node (`.nvmrc`, `engines`), php, python, go. Use the version manager present (`nvm`, `fnm`, `asdf`, `pyenv`, `phpenv`) or a container with the CI image.
3. Do a clean install with the CI command, not the dev one:

| Stack | Clean install (CI style) | Typical check commands |
|---|---|---|
| npm | `npm ci` | `npm run lint`, `npm run build`, `npm test` |
| pnpm | `pnpm install --frozen-lockfile` | `pnpm lint`, `pnpm build`, `pnpm test` |
| yarn | `yarn install --frozen-lockfile` (v1) / `yarn install --immutable` (berry) | `yarn lint`, `yarn build`, `yarn test` |
| composer | `composer install --no-interaction --prefer-dist` | `vendor/bin/phpunit`, `vendor/bin/phpstan analyse`, `vendor/bin/pint --test` |
| pip | `pip install -r requirements.txt` in a fresh venv | `pytest`, `ruff check .`, `mypy .` |
| poetry | `poetry install --no-interaction` | `poetry run pytest`, `poetry run ruff check .` |
| go | `go mod download` | `go build ./...`, `go vet ./...`, `go test ./...` |
| cargo | `cargo fetch --locked` | `cargo build --locked`, `cargo clippy -- -D warnings`, `cargo test --locked` |
| dotnet | `dotnet restore` | `dotnet build --no-restore`, `dotnet test --no-build` |

4. Set the same env vars (names from the workflow, dummy values for secrets). Never print real secrets.

## Passes locally, fails in CI

Check in this order:
1. Runtime or tool version differs (node major, php minor, lockfile format).
2. Stale local state: `node_modules`, `vendor`, build cache, `.env`, generated files that are git-ignored.
3. Case-sensitive paths: macOS is case-insensitive, CI runners on Linux are not.
4. Files not committed: run `git status --short --ignored` and see what the build reads.
5. Test order or parallelism: run with the CI flags (`--runInBand`, `--parallel`, shard index).
6. Timezone, locale, and current date assumptions: run with `TZ=UTC`.
7. Network or service containers missing locally (database, redis): check the workflow `services:` block.
8. Matrix: the failing job may use an OS or version that is not the default.

## Flaky failures

- Confirm flakiness: the same commit failed and passed. Look at the failing test, not the rerun.
- Common causes: fixed sleeps, unseeded randomness, shared database state between tests, port collisions, date and time boundaries, unordered collections.
- Fix the cause (wait on a condition, isolate state, seed, sort). A retry wrapper is acceptable only for external network calls and must be reported.

## Report as needs-human

Stop and report, with exact names, when the cause is: a missing secret or variable, a runner permission, branch protection, a deleted action version, a quota, or a self-hosted runner problem.
