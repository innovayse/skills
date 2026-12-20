---
name: database-migration
description: Creates safe, reversible database schema and data migrations with the project's migration tool. Use when asked to "add a column/table/index", "rename or drop a field", "backfill data", "write a migration". Not for writing queries (sql-query).
---

# Database Migration

Deliver a migration that applies and rolls back cleanly, is safe for live traffic, and matches the application code.

## Inputs to collect
- Detect the tool: run `scripts/detect-migration-tool.sh .` (prints tool, status and create commands, migration dirs with the 2 newest files, engine hints; `-h` for usage).
- Read the 2 latest migrations to copy naming, style and down/rollback format.
- Run the tool's status command (full command table per tool in `references/tool-commands.md`: `npx prisma migrate status`, `php artisan migrate:status`, `alembic current`, `python manage.py showmigrations`, `goose status`).
- Identify the engine and table size (`SELECT count(*)`), and whether the app is deployed live.
- Ask the user only if unclear: nullable vs required, default value, data to preserve, downtime allowed.

## Procedure
1. Describe the change as small, ordered steps. One concern per migration (schema or data, not both).
2. Generate the file with the tool's generator (`migrate dev --create-only`, `make:migration`, `alembic revision`, `makemigrations`) so the timestamp and naming are correct. Do not hand-edit applied migrations.
3. Write the up and the down (rollback). If a step is irreversible (drop column/table) → say so in the file and the report.
4. Make it safe for a live app (step-by-step recipes for add column, backfill, index, rename, type change, drop, foreign key: `references/safe-ddl-recipes.md`):
   - Add a column as nullable or with a default, backfill in batches, then add `NOT NULL` in a later migration.
   - Create indexes concurrently where supported (`CREATE INDEX CONCURRENTLY` in Postgres; keep outside a transaction).
   - Rename/drop with expand-contract: add new, write both, backfill, switch reads, drop old in a later release.
   - Add foreign keys as `NOT VALID` then `VALIDATE` on large tables where supported.
5. Backfills: batch by primary key range, no single huge `UPDATE`, safe to re-run.
6. Update models/ORM schema, types and code that use the changed columns in the same change.
7. Apply to a local or disposable database only: run up, run down, run up again. Check the resulting schema with the tool's diff/`\d`.
8. If the target is staging/production → do not apply; give the exact command and ask the user.

## Verification
- Run `scripts/lint-migration.py <migration-file>`; fix every ERROR and justify each WARN in the report.
- Follow the "Up / down / up routine" and disposable database setup in `references/tool-commands.md`.
- Up, down, up all succeed on a local database seeded with sample rows.
- The tool's status shows the migration applied and no schema drift (`prisma migrate diff`, `alembic check`, `makemigrations --check`).
- Run the project's build/typecheck so code matches the new schema.
- Take the deploy order from the table at the end of `references/tool-commands.md`.

## Output
```
Migration: <file path>
Change: <tables/columns/indexes>
Reversible: <yes | no, why>
Live-safety: <steps taken, expected locks>
Verified: <up/down/up result, status output>
Deploy order: <migration before/after code, command to run>
```

## Rules
- NEVER run a migration against production or shared databases without explicit user approval.
- NEVER edit or delete a migration that is already applied or merged.
- NEVER drop data without a confirmed backup and approval.
- MUST provide a rollback or state clearly that none exists.
- MUST NOT put secrets or environment-specific values in migrations.
- Keep the diff to the migration plus required model/code updates.

## Common mistakes
- Adding `NOT NULL` without default on a populated table → add nullable, backfill, then enforce.
- Non-concurrent index on a big Postgres table → `CONCURRENTLY`.
- One giant `UPDATE` backfill → batch it.
- Dropping a column the running code still reads → deploy code first, drop later.
- Forgetting to update models/types → change them in the same commit.
