# Secrets handling, rotation and environment wiring

Open this file when: a real env file is tracked, a secret may have leaked, or you wire CI/deploy variables (Procedure steps 3, 9, 10).

## Leak triage (secret found in git)
1. Confirm: `git ls-files | grep -E '(^|/)\.env($|\.)'` and `git log --all --oneline -- <file>`.
2. Untrack, keep local copy: `git rm --cached <file>`; add the ignore rule; commit only if the user asked for commits.
3. Report to the user: which file, which KEY names (not values), that history still contains them.
4. Recommend rotation in this order: provider API keys and tokens, database passwords, signing/JWT secrets (invalidates sessions, warn the user), webhook secrets.
5. Offer history rewrite (`git filter-repo`) only as an option requiring explicit approval and a coordinated force-push. Rotation is the real fix; rewriting is cleanup.
6. Never paste the secret into the report, a commit message, or a command line that lands in shell history.

## Where values live
| Environment | Source of truth | Notes |
|---|---|---|
| Local dev | `.env` (ignored), copied from `.env.example` | Dev-only credentials, never production ones |
| CI | CI secret store (`secrets.X`, protected variables) | Mask in logs; no `echo $SECRET`; no `set -x` around secret use |
| Staging | Platform variables or secret manager | Separate credentials from prod |
| Production | Platform variables, secret manager, or orchestrator secrets | Rotate on a schedule and on staff change |

## Wiring snippets
GitHub Actions:
```yaml
env:
  APP_ENV: production            # non-secret: inline is fine
steps:
  - run: ./deploy.sh
    env:
      DATABASE_URL: ${{ secrets.DATABASE_URL }}   # secret: from store only
```
Compose (runtime, not build):
```yaml
services:
  app:
    env_file: [.env]             # file stays out of git and out of the image
    environment:
      APP_ENV: production
```
Docker: never `ARG SECRET`/`ENV SECRET=...` (visible in `docker history`). For build-time secrets use BuildKit: `RUN --mount=type=secret,id=npmrc ...`.

## Classification checklist per key
- Secret? (grants access, signs data, or is a password) then store-only, never prefixed public, redact in logs.
- Public? (URL, feature flag, public key) then may be prefixed for the frontend.
- Required? then no default. Optional? then a documented safe default in the config module.
- Environment-specific? then it must differ between dev/staging/prod; never share secret values across them.

## Redaction in output
- Config dumps: print key names and set/unset, never values. `Object.keys(config)` or `key: value ? "set" : "unset"`.
- Error messages: `Missing required env var STRIPE_SECRET_KEY`, never `invalid value "sk_live_..."`.
- Wrap secrets in the language's opaque type when available (`SecretStr`, `SensitiveParameter`, custom `toJSON` returning `"[redacted]"`).
