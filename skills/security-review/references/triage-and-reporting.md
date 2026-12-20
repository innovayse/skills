# Triage, severity and reporting

Open this file at Procedure steps 4 to 7, and before writing the final report.

## Dependency audit commands
| Stack | Command | Notes |
|---|---|---|
| npm | `npm audit --omit=dev` | add `--json` for parsing |
| pnpm | `pnpm audit --prod` | |
| yarn classic | `yarn audit --groups dependencies` | |
| yarn berry | `yarn npm audit --environment production` | |
| composer | `composer audit` | |
| pip | `pip-audit -r requirements.txt` | needs `pip-audit` installed |
| poetry | `poetry export -f requirements.txt --without-hashes \| pip-audit -r /dev/stdin` | |
| go | `govulncheck ./...` | reports only reachable calls |
| cargo | `cargo audit` | needs `cargo-audit` |
| dotnet | `dotnet list package --vulnerable --include-transitive` | |
If the tool is missing or offline, write "not run: <reason>" under Commands run. Do not install global tools without asking.
Keep an advisory only if the vulnerable function or feature is used by the code (grep the package's API in the repo) and the version in the lockfile is affected.

## Secret handling
- Run `scripts/scan-secrets.py` for the working tree, or `scripts/scan-secrets.py --diff origin/main...HEAD` for a branch.
- History check for one pattern: `git log -S"<pattern>" --oneline --all`.
- A hit is a candidate. Open the file; decide: real credential, test fixture, or placeholder.
- Real credential: severity High or Critical depending on the access it grants. Required action: rotate it at the provider, then remove it; removing it from git does not undo exposure.
- Never copy the value into the report. Report `path:line` and the last 4 characters at most.

## Severity matrix
| Reachability \ Impact | Code exec / full data / account takeover | Limited data / privilege step | Minor leak / hardening |
|---|---|---|---|
| Unauthenticated, internet | Critical | High | Medium |
| Authenticated, any user | High | Medium | Low |
| Admin only or internal network | Medium | Low | Info |
Adjust one level down if an existing control (WAF rule, framework escaping, network policy) partly blocks the path; say which control. Adjust up if it chains with another finding.

## Confirmation test (all four must be answerable)
1. Which untrusted input? (name the entry point and parameter)
2. Which sink? (`path:line`)
3. What transformation or check lies between them? (show it is missing or bypassable)
4. What can an attacker do? (one sentence)
If one answer is unknown, move the item to "Needs manual check".

## Finding template
```
N. [High] SQL injection in order search - src/orders/search.ts:34
   Path: GET /orders?sort= (req.query.sort) -> db.query(`... ORDER BY ${sort}`) at line 34
   Impact: attacker reads or alters any table the DB user can access
   Fix: map sort to an allow-list: `const col = {date:"created_at", total:"total"}[sort] ?? "created_at"`
```

## Remediation patterns
- SQL: placeholders (`db.query("... WHERE id = $1", [id])`); identifiers from an allow-list.
- Shell: `execFile("cmd", [arg])`, `subprocess.run([...], shell=False)`.
- XSS: render as text; sanitize rich HTML with a maintained sanitizer using an allow-list.
- Authorization: central policy check; `WHERE id = ? AND owner_id = ?`.
- Passwords: argon2id or bcrypt cost >= 12.
- Tokens: `crypto.randomBytes(32)`, `secrets.token_urlsafe(32)`, `random_bytes(32)`.
- SSRF: resolve host, check IP against the block list, then connect to that IP.

## Report checklist
- Sorted Critical to Info; each finding has path:line, path, impact, fix.
- Secrets masked or location only.
- "Not covered" lists skipped areas (infra, third-party services, frontend bundles).
- "Commands run" lists each audit/grep/script with its outcome.
- No code was changed.
