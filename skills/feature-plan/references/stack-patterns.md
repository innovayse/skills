# Stack patterns: where a feature usually touches the code

Open this file at step 3 (map touchpoints) after `scripts/detect-stack.sh` names the stack. Treat these as search hints only; the repo's actual layout wins. Confirm every path with `ls` before putting it in the plan.

## Node / TypeScript

| Concern | Typical locations | Notes |
|---|---|---|
| Routes / handlers | `src/routes`, `src/api`, `app/api` (Next.js), `pages/api`, `src/controllers` | Next.js app router: `app/<segment>/route.ts`, `page.tsx` |
| Services / logic | `src/services`, `src/lib`, `src/modules/<name>` | Follow the existing layering |
| Data | `prisma/schema.prisma`, `drizzle/`, `src/models`, `migrations/` | Prisma: `prisma migrate dev`; Drizzle: `drizzle-kit generate` |
| Validation | `zod`, `joi`, `class-validator` schemas near the route | Share the schema between client and server if the repo does |
| UI | `src/components`, `src/app`, `src/pages`, `src/hooks` | Check state library and styling convention first |
| Tests | `*.test.ts`, `*.spec.ts`, `__tests__/` | Runner from `scripts` in `package.json` |
| Config | `.env.example`, `src/config`, `next.config.js` | Document every new variable |

## PHP / Laravel

| Concern | Typical locations |
|---|---|
| Routes | `routes/web.php`, `routes/api.php` |
| Controllers / requests | `app/Http/Controllers`, `app/Http/Requests` (validation) |
| Logic | `app/Services`, `app/Actions`, `app/Models` |
| Data | `database/migrations`, `database/factories`, `database/seeders` |
| Auth | `app/Policies`, `app/Providers/AuthServiceProvider.php`, gates, middleware |
| Async | `app/Jobs`, `app/Listeners`, `app/Events`, `config/queue.php` |
| UI | `resources/views` (Blade), `resources/js` (Inertia/Vue/React) |
| Tests | `tests/Feature`, `tests/Unit` |
| Config | `config/*.php`, `.env.example` |

## Python

| Concern | Typical locations |
|---|---|
| Django | `urls.py`, `views.py`, `models.py`, `migrations/`, `serializers.py`, `admin.py`, `templates/` |
| FastAPI | `routers/`, `schemas/` (pydantic), `models/`, `alembic/versions/`, `dependencies.py` |
| Flask | `blueprints/`, `models.py`, `migrations/` |
| CLI / library | `pyproject.toml` entry points, package `__init__.py` exports |
| Tests | `tests/`, `conftest.py` |

## Go

| Concern | Typical locations |
|---|---|
| Entry | `cmd/<name>/main.go` |
| Handlers | `internal/http`, `internal/handler`, router registration file |
| Logic | `internal/service`, `internal/<domain>` |
| Data | `internal/repository`, `migrations/`, `sqlc.yaml` |
| Tests | `*_test.go` next to the code |

## Rust

| Concern | Typical locations |
|---|---|
| Entry | `src/main.rs`, `src/lib.rs`, `src/bin/` |
| Modules | `src/<module>.rs` or `src/<module>/mod.rs`, declared in the parent |
| Crates | workspace `Cargo.toml` `members` |
| Tests | `#[cfg(test)]` modules, `tests/` |

## .NET

| Concern | Typical locations |
|---|---|
| Entry | `Program.cs`, `Startup.cs` |
| API | `Controllers/`, minimal API route mapping in `Program.cs` |
| Data | `Migrations/`, `DbContext` class, entity classes |
| Tests | `*.Tests` project |

## Cross-stack search recipes

```
grep -rIn "<similar feature name>" --exclude-dir={node_modules,vendor,dist,.git} .
grep -rIn "process.env\.\|getenv(\|os.environ\|env(" . --exclude-dir={node_modules,vendor,.git} | head -30
git log --oneline --stat -5 -- <closest similar feature path>     # how the last similar change was shaped
```

The last command is the best template for step ordering: copy the shape of a past change that added a comparable feature.
