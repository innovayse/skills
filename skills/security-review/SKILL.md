---
name: security-review
description: Audit code or a diff for vulnerabilities (injection, auth, secrets, XSS, SSRF, unsafe deps); report severity-ranked findings with fixes. Use when the user says "security review", "audit for vulnerabilities", "check for secrets". Not for general bugs (code-review).
---

# Security Review

Outcome: a severity-ranked list of confirmed vulnerabilities with exploit path, file:line and a specific remediation, and explicit coverage notes.

## Inputs to collect
- Scope: `git diff <base>...HEAD` for a branch, `git diff` for working tree, or the named paths/service.
- Stack: `ls`, then read `package.json`, `composer.json`, `requirements.txt`/`pyproject.toml`, `go.mod`, `Cargo.toml`, `Dockerfile`.
- Entry points: routes/controllers, CLI args, queue consumers, webhooks (`grep -rnE "route|router|@(Get|Post)|app\.(get|post)" .`).
- Auth model: how identity and permissions are checked.
Ask the user only if scope is unclear or the threat model (public internet vs internal) changes severity.

## Procedure
1. Map trust boundaries: list every place untrusted input enters (HTTP, files, env, DB content from users, third-party webhooks).
2. Secrets scan on scope: run `scripts/scan-secrets.py` (whole tree) or `scripts/scan-secrets.py --diff <base>...HEAD` (branch); it prints masked values only. Manual fallback: `grep -rnEi "(api[_-]?key|secret|token|passwd|password|BEGIN (RSA|EC|OPENSSH) PRIVATE)" --exclude-dir={node_modules,vendor,.git} .`; check `.env*` is gitignored and absent from `git ls-files`. Use `git log -S"<pattern>" --oneline` for history leaks.
3. Run `scripts/find-sinks.sh` (or `-c <category>`) to list sink candidates, then trace each input to its sink. Open `references/vulnerability-checklist.md` for per-class checks and safe patterns. Check:
   - Injection: SQL/NoSQL built by string concat, shell `exec`/`system`, template injection, `eval`, unsafe deserialization.
   - XSS: unescaped output, `innerHTML`, `dangerouslySetInnerHTML`, `v-html`.
   - Path traversal and file upload: unvalidated paths, type/size limits.
   - SSRF and open redirect: user-controlled URLs fetched or redirected to.
   - AuthN/AuthZ: missing checks on routes, IDOR (object ownership not verified), weak session/JWT handling, missing CSRF protection.
   - Crypto: weak hashing for passwords (need bcrypt/argon2), hardcoded keys, `Math.random` for tokens.
   - Config: debug on, permissive CORS, missing security headers, verbose errors, default credentials.
   - Data exposure: sensitive fields in logs or API responses.
4. Dependencies: run the stack's audit; commands per stack are in `references/triage-and-reporting.md` (`npm audit --omit=dev`, `pnpm audit`, `composer audit`, `pip-audit`, `govulncheck ./...`, `cargo audit`) if available; report only exploitable-in-context items as findings.
5. Confirm each candidate: show the concrete path from input to sink and why no existing guard stops it. Drop what you cannot confirm; list unverified items separately as "needs manual check".
6. Rate by impact and reachability using the severity matrix in `references/triage-and-reporting.md`: Critical (remote, unauthenticated, data/RCE), High, Medium, Low, Info.
7. Write remediation per finding: exact code change or config, using the framework's safe API (parameterized query, output encoding, policy check).
8. Do not change code unless the user asks.

## Bundled files
- `scripts/scan-secrets.py [paths] [--diff [RANGE]]`: run at step 2; exit 1 when candidates exist. Values are masked.
- `scripts/find-sinks.sh [-c category] [paths]`: run at step 3; candidates are leads, not findings.
- `references/vulnerability-checklist.md`: open at step 3; vulnerability classes, how to confirm, safe patterns.
- `references/triage-and-reporting.md`: open at steps 4 to 7; audit commands per stack, secret handling, severity matrix, finding template.

## Verification
- Each finding has `path:line` re-opened and checked.
- Each finding has an input, a sink and a missing control stated.
- Commands run (audit, grep) are listed with results.
- Secrets found are reported by location only, never by value.

## Output
```
Security review: <scope>
Summary: <n> Critical, <n> High, <n> Medium, <n> Low
1. [Severity] <title> - path:line
   Path: <input> -> <sink>
   Impact: <effect>
   Fix: <specific change>
Needs manual check: <items>
Not covered: <areas skipped>
Commands run: <list>
```

## Rules
- NEVER print secret values; mask all but the last 4 characters or give location only.
- NEVER test against live or third-party systems; analyze code and local runs only.
- NEVER report theoretical issues as confirmed.
- NEVER modify code, rotate keys or purge history without the user's approval.
- If a real secret is committed → say it must be rotated; removal from git alone is insufficient.
- Do not mention AI tools or vendors in the report.

## Common mistakes
- Flagging every `eval`-like string without tracing input → confirm reachability.
- Checking only the diff → read the surrounding auth and validation code.
- Forgetting authorization (IDOR) while checking authentication → verify ownership checks.
- Trusting client-side validation → require server-side checks.
- Reporting `npm audit` output verbatim → filter to what the code actually calls.
- Leaking the secret in the report → mask it.
