# Commands by package manager

Open this file at Procedure steps 3-5 and when a command in SKILL.md needs a variant for the detected manager. Use only the manager that owns the existing lockfile.

## Cheat sheet
| Task | npm | pnpm | yarn (berry) | composer | pip / poetry / uv | go | cargo |
|---|---|---|---|---|---|---|---|
| Clean install | `npm ci` | `pnpm i --frozen-lockfile` | `yarn install --immutable` | `composer install` | `pip install -r req.txt` / `poetry install` / `uv sync --frozen` | `go build ./...` | `cargo build --locked` |
| Outdated | `npm outdated` | `pnpm outdated` | `yarn upgrade-interactive` | `composer outdated --direct` | `pip list --outdated` / `poetry show --outdated` | `go list -u -m all` | `cargo outdated` |
| Upgrade one to range | `npm i pkg@^X` | `pnpm up pkg@^X` | `yarn up pkg@^X` | `composer require vendor/pkg:^X` | `pip install -U pkg==X` / `poetry add pkg@^X` / `uv add pkg>=X` | `go get mod@vX && go mod tidy` | `cargo update -p crate --precise X` |
| Upgrade within range | `npm update pkg` | `pnpm up pkg` | `yarn up pkg` | `composer update vendor/pkg --with-dependencies` | `poetry update pkg` | `go get -u mod` | `cargo update -p crate` |
| Why installed | `npm explain pkg` | `pnpm why pkg` | `yarn why pkg` | `composer why vendor/pkg` | `pip show pkg` / `poetry show --tree` | `go mod why -m mod` | `cargo tree -i crate` |
| Why blocked | `npm explain pkg` | `pnpm why pkg` | `yarn why pkg` | `composer why-not vendor/pkg X` | `pipdeptree -r -p pkg` | `go mod graph` | `cargo tree -i crate` |
| Audit | `npm audit` | `pnpm audit` | `yarn npm audit` | `composer audit` | `pip-audit` | `govulncheck ./...` | `cargo audit` |
| Remove | `npm rm pkg` | `pnpm rm pkg` | `yarn remove pkg` | `composer remove vendor/pkg` | `pip uninstall pkg` / `poetry remove pkg` | edit imports, `go mod tidy` | `cargo remove crate` |
| Dedupe | `npm dedupe` | `pnpm dedupe` | `yarn dedupe` | n/a | n/a | `go mod tidy` | n/a |

Yarn classic (v1): `yarn install --frozen-lockfile`, `yarn upgrade pkg@^X`, `yarn audit`, `yarn outdated`.

## Overrides for a patched transitive dependency
| Manager | Field |
|---|---|
| npm | `"overrides": { "pkg": "^X" }` in package.json |
| pnpm | `"pnpm": { "overrides": { "pkg": "^X" } }` |
| yarn | `"resolutions": { "pkg": "^X" }` |
| composer | require the safe version directly, or `conflict` the vulnerable range |
| pip | add a constraint line `pkg>=X` to a constraints file |
| go | `replace` or `go get mod@fixed` |
Remove the override once the direct dependency ships the fix; leave a comment line in the PR notes, not in lockfiles.

## Audit interpretation
| Finding | Action |
|---|---|
| Fix available, patch/minor | Upgrade in the security group |
| Fix needs a major | Treat as a major upgrade, one at a time |
| Dev-only dependency, not shipped | Note as low risk; fix if cheap |
| No fix released | Report advisory id, affected path, exposure; consider override or replacement; do not hide it |
| False positive (code path unused) | Report with justification; do not suppress without the user's approval |
Never run `npm audit fix --force`; it applies breaking majors blindly. `npm audit fix` (without force) is acceptable only when you review the diff afterwards.

## Detect unused dependencies
- JS: `npx depcheck` then grep each candidate (`grep -rn "from 'pkg'\|require('pkg')"`) and check config files, scripts and plugins that load it by name (eslint, babel, postcss, jest).
- PHP: `composer-unused` if installed, else grep for `use Vendor\`.
- Python: `deptry .` or `pip-extra-reqs` if installed, else grep imports (import name can differ from package name).
- Go: `go mod tidy` removes unused modules.
- Treat results as candidates; remove only after grep and a green build.
