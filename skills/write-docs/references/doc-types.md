# Doc types: structure and quality rules

Open this file at step 3 or 4 of the procedure when writing a README, API reference, or guide.

## README

Order: name and one-sentence purpose, requirements, install, quick start, configuration, common tasks, project layout (only if non-obvious), contributing, license. The starting skeleton is `assets/README-template.md`.

Rules:
- The first screen answers: what is this, who is it for, how do I run it.
- Requirements list tool versions taken from manifests (`engines`, `require`, `requires-python`, `go` directive, `rust-version`).
- Install and run commands use the detected package manager only (run `scripts/detect-doc-context.sh`).
- Configuration is a table: variable, required, default, meaning. Names come from `.env.example` or the code that reads them; values are dummy.
- Quick start is one copy-paste block that works from a fresh clone.
- Common tasks are the manifest scripts (dev, build, test, lint) with a one-line meaning each.
- Do not include badges, marketing text, or screenshots that cannot be verified.

## Package manager command map

| Lockfile | Install | Run script | Add dependency |
|---|---|---|---|
| `package-lock.json` | `npm ci` | `npm run <s>` | `npm install <pkg>` |
| `pnpm-lock.yaml` | `pnpm install` | `pnpm <s>` | `pnpm add <pkg>` |
| `yarn.lock` | `yarn install` | `yarn <s>` | `yarn add <pkg>` |
| `bun.lockb` | `bun install` | `bun run <s>` | `bun add <pkg>` |
| `composer.lock` | `composer install` | `composer run <s>` | `composer require <pkg>` |
| `poetry.lock` | `poetry install` | `poetry run <cmd>` | `poetry add <pkg>` |
| `uv.lock` | `uv sync` | `uv run <cmd>` | `uv add <pkg>` |
| `requirements.txt` | `pip install -r requirements.txt` | `python <file>` | `pip install <pkg>` |
| `go.sum` | `go mod download` | `go run ./cmd/<name>` | `go get <pkg>` |
| `Cargo.lock` | `cargo fetch` | `cargo run` | `cargo add <pkg>` |

## API reference

Per endpoint or function, in this shape:

```
### POST /orders
Creates an order for the authenticated user.

Parameters (body)
| Name | Type | Required | Default | Description |
|---|---|---|---|---|
| items | array | yes | - | Line items; at least one |

Response 201: { "id": string, "status": "pending" }
Errors: 401 not authenticated; 422 validation failed (field errors in `errors`)

Example
curl -X POST http://localhost:3000/orders -H "Content-Type: application/json" -d '{"items":[{"sku":"A1","qty":2}]}'
```

Rules:
- Read parameters, types, defaults, and status codes from the handler, schema, or signature; never from memory.
- Document auth requirements and rate limits only if the code enforces them.
- Show one minimal example and, if useful, one error example.
- If an OpenAPI/Swagger file exists, update it instead of duplicating its content, or generate docs from it.

## Guides (how-to and tutorials)

- Title states the task: "Add a new payment provider".
- Prerequisites first, then numbered steps, each step one action and its expected result.
- End with how to verify success and common errors with fixes.
- Every command is run once before it is written down.

## Changing existing docs

1. Read the whole file first; keep headings, order, tone, language, and line wrapping.
2. Fix only wrong or missing parts. Do not reformat untouched sections.
3. When code and docs disagree, trust the code and record the discrepancy for the report.
4. Remove sections that describe deleted features instead of leaving them.

## Writing style

- Short sentences, active voice, imperative for steps ("Run `npm test`").
- One idea per paragraph; lists for parallel items; tables for options.
- Code fences always carry a language tag (`bash`, `json`, `ts`, `php`, `python`).
- Use the same term for the same thing throughout.
- No filler openings ("This document describes..."), no future promises.
