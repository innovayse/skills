---
name: env-config
description: Add, validate and document application configuration and secrets across dev, staging and production. Use when adding env vars, API keys, .env files, config modules or per-environment settings. Not for logging setup (logging-monitoring) or container builds (docker-deploy).
---

# Env Config

Every setting the code reads is named, validated at startup, documented in `.env.example`, and no secret is committed or logged.

## Inputs to collect
0. Run `python3 scripts/env-audit.py .` from the project root first. It lists env keys read in code, diffs them against `.env.example`, flags tracked env files, missing `.gitignore` rules and files reading the environment directly. Use its output as the starting task list.
1. Detect the stack: `ls package.json composer.json pyproject.toml requirements.txt go.mod Cargo.toml 2>/dev/null`.
2. Find existing config: `ls -a | grep -iE '^\.env|config'` and `git ls-files | grep -iE '\.env|config'`.
3. Find reads: `grep -rnE "process\.env|import\.meta\.env|os\.environ|os\.Getenv|getenv\(|env\(" --include='*.*' . --exclude-dir={node_modules,vendor,.git,dist}`.
4. Read `.gitignore` and the CI/deploy config (`.github/workflows`, `Dockerfile`, `docker-compose*.yml`) to see how values are injected.
5. Ask the user only if the environments (dev/staging/prod) or the secret store in use cannot be determined from the repo.

## Procedure
1. List every setting needed. Name each in UPPER_SNAKE_CASE with a service prefix when ambiguous (`STRIPE_SECRET_KEY`). Classify each as required, optional (with default), secret or public.
2. Check `.gitignore`. If `.env`, `.env.local`, `.env.*.local` are missing, add them BEFORE creating any real env file. Keep `.env.example` tracked.
3. Check history for leaks: `git log --all --oneline -- .env` and `git ls-files | grep -E '^\.env($|\.)'`. If a real env file is tracked → follow the leak triage in `references/secrets-and-environments.md` (untrack, report key names, recommend rotation).
4. Create or update `.env.example` (start from `assets/env.example.template` if none exists): every key, a safe placeholder (`changeme`, `https://example.com`, never a real value), and a one-line comment (purpose, format, required/optional).
5. Create ONE config module. For a ready pattern in your stack (zod, pydantic-settings, Laravel config, Go, Rust, .NET) read `references/config-modules.md`. Typical paths: `src/config.ts`, `config/settings.py`, `config/app.php`, `internal/config/config.go`. All code imports from it; no other file reads the environment directly.
6. In that module parse and validate at startup: type-cast numbers and booleans, check URL/enum formats, apply defaults only to optional keys. If a required key is missing or invalid → throw an error naming the key (never its value) and exit non-zero.
7. Replace scattered direct reads and hardcoded URLs/keys with imports from the config module.
8. Frontend bundles: expose only public values using the framework prefix (`VITE_`, `NEXT_PUBLIC_`, `NUXT_PUBLIC_`). Never prefix a secret.
9. Separate environments: `.env.development`, `.env.production` (or platform variables). Production values live in the platform secret store or CI variables, not in files in the repo.
10. For CI, compose and platform wiring snippets read `references/secrets-and-environments.md`. Wire CI/deploy to supply the variables (`env:` in workflow, `secrets.X`, compose `environment:`/`env_file:`). Do not bake secrets into images or build args.

## Verification
- Re-run `python3 scripts/env-audit.py .`; it must print `Result: OK` or only warnings you can justify.
- Start the app or run the build with a complete env → succeeds.
- Unset one required key and start → fails fast with a message naming that key.
- `git status --short` shows no real `.env*` file staged; `git check-ignore -v .env` prints a rule.
- `grep -rnE "process\.env|os\.environ|os\.Getenv|getenv\(" <src>` matches only the config module.
- Every key read in code appears in `.env.example`, and vice versa (compare the two lists).

## Output
```
Config: <N> settings (<R> required, <O> optional, <S> secret)
Added/changed: <files>
Validation: <where, behavior on missing key>
Environments: <dev/staging/prod: how values are supplied>
Verified: <commands run and results>
Action needed from you: <values to set, secrets to rotate, or "none">
```

## Rules
- NEVER commit, print, log or echo secret values, including in errors and the final report.
- NEVER hardcode keys, tokens, passwords or environment-specific URLs in source.
- NEVER put real values in `.env.example`.
- NEVER reuse production secrets in dev or staging.
- NEVER rewrite git history without explicit user approval; recommend rotation first.
- Required keys have no default; only optional keys get defaults.
- Keep `.env.example` in sync with the code in the same change.

## Common mistakes
- Creating `.env` before updating `.gitignore` → ignore first, create second.
- Reading `process.env` in many files → route all reads through the config module.
- Treating a committed secret as fixed after deleting the file → it stays in history; revoke and rotate it.
- Validating lazily on first use → validate at startup so bad config fails at boot.
- Prefixing a secret with `VITE_`/`NEXT_PUBLIC_` → those values ship to the browser.
- Parsing booleans with truthiness (`"false"` is truthy) → compare the string explicitly.
