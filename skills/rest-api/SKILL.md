---
name: rest-api
description: Adds, changes or deprecates REST/HTTP API endpoints with validation, auth, consistent errors, status codes, pagination and docs. Use when asked to "add an endpoint", "create a route", "change the API response", "version/deprecate an endpoint". Not for calling third-party APIs (api-integration).
---

# REST API Endpoint

Deliver a working endpoint that follows the project's existing conventions for routing, validation, auth, errors and docs, proven by a real request.

## Inputs to collect
- Run `git status --short` and `ls` to find the framework (package.json, composer.json, requirements.txt/pyproject.toml, go.mod, Cargo.toml).
- List existing routes: run `scripts/find-routes.sh . <resource-name>` (supports Express/Nest, Laravel, Django/Flask/FastAPI, Go, Rails, Spring, ASP.NET). Run `scripts/find-routes.sh -h` for usage.
- Read 2 existing endpoints in the same area end to end (route, handler, schema, service, docs entry).
- Find the API spec if any: `ls openapi* swagger* docs 2>/dev/null`.
- Ask the user only if unknown: resource name, auth requirement, or whether the change breaks existing clients.

## Procedure
1. Define the contract first (for status codes, error body, pagination and versioning details open `references/http-conventions.md`): method, path, request body/query/params, success response, error responses. Use plural nouns, no verbs in paths (`POST /orders`, not `/createOrder`).
2. Pick the method: GET read (no side effects), POST create, PUT full replace, PATCH partial, DELETE remove. Make PUT/DELETE idempotent.
3. Pick status codes: 200 read/update, 201 create (+`Location` header), 204 no body, 400 malformed, 401 unauthenticated, 403 forbidden, 404 missing, 409 conflict, 422 validation, 429 rate limit.
4. Copy the project's validation mechanism (zod, joi, pydantic, FormRequest, struct tags). Validate type, length, range and enum for every input; reject unknown fields if the project does.
5. Apply the same auth middleware/guard as sibling routes. Check ownership/permission per resource (prevent access to other users' IDs).
6. Implement the handler thin: parse, call service/repository, map result to response. Keep business logic out of the handler.
7. Return the project's standard error shape. If none exists → `{"error":{"code":"...","message":"..."}}` and use it everywhere.
8. For list endpoints add pagination (`limit` with a max, `cursor` or `page`), stable sort, and a total or next-cursor in the response.
9. If the change alters an existing response or path → keep the old behavior, add the new one (new field, `/v2`), and mark old as deprecated (`Deprecation`/`Sunset` header, docs note).
10. Update the OpenAPI/docs entry and any client types in the same change.

## Verification
- Before reporting done, walk `references/endpoint-checklist.md` and fix every unticked item.
- Exercise each case with `scripts/check-endpoint.sh METHOD URL [-H ...] [-d ...] [-e STATUS]`; it prints status, headers, body preview and warns when the body leaks a stack trace or SQL.
- Run the project's build/typecheck/lint (`npm run build`, `composer lint`, `go vet ./...`, `ruff check`).
- Start the app and call the endpoint (via the script above or `curl -i`): one success case, one validation failure, one unauthenticated call, one missing resource. Confirm status codes and body shape.
- Do not write or edit test files unless the user asks.

## Output
```
Endpoint: <METHOD> <path>
Files changed: <list>
Contract: request <fields>, response <status + shape>, errors <codes>
Verified: <commands run and result>
Breaking changes: <none | description + migration>
```

## Rules
- MUST follow existing naming, folder and error conventions over personal preference.
- MUST validate all input and authorize every non-public route.
- NEVER return stack traces, SQL or internal paths in responses.
- NEVER put secrets or tokens in URLs or query strings.
- NEVER remove or rename a public field/path without a deprecation step.
- Keep the diff minimal; do not refactor unrelated routes.

## Common mistakes
- Returning 200 with an error body → use the correct 4xx/5xx code.
- Unbounded list queries → enforce a default and maximum `limit`.
- Checking authentication but not ownership → add a per-resource permission check.
- Using GET for state changes → use POST/PUT/PATCH/DELETE.
- Updating code but not the OpenAPI/docs → update the spec in the same change.
