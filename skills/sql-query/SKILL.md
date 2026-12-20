---
name: sql-query
description: Writes, fixes and optimizes SQL queries safely with correct joins, parameters, indexes and EXPLAIN checks. Use when asked to "write a query", "fix this SQL", "optimize slow query", "report with joins/aggregates". Not for schema changes (database-migration) or general slowness (performance).
---

# SQL Query

Deliver a correct, parameterized, efficient query whose result and plan have been checked against the real schema.

## Inputs to collect
- Identify the engine: `grep -rniE "postgres|mysql|mariadb|sqlite|mssql|oracle" package.json composer.json pyproject.toml docker-compose* .env* 2>/dev/null | head`.
- Read the real schema, never guess: migrations folder, `schema.sql`, ORM models, or run `\d table` (psql), `SHOW CREATE TABLE t` (mysql), `.schema t` (sqlite).
- If the engine is unclear or you are porting a query, open `references/dialect-differences.md` (params, quoting, limits, upsert, JSON, explain per engine).
- Find how the app runs queries (ORM, query builder, raw driver) and match it.
- Ask the user only if unclear: expected output columns, filters, ordering, and approximate table sizes.

## Procedure
1. State the question as: grain of one result row, columns needed, filters, ordering, limit.
2. Confirm table/column names, types, keys, nullability and existing indexes from the schema.
3. Pick the shape from `references/query-patterns.md` (anti-join, latest-per-group, window functions, pre-aggregation, keyset pagination, sargable rewrites). Write the query with explicit column lists (no `SELECT *` in app code), explicit `JOIN ... ON`, table aliases, and qualified columns.
4. Choose join type deliberately: INNER when both sides must exist, LEFT when optional. Put filters on the right table in `ON` for LEFT joins, otherwise in `WHERE`.
5. Handle NULLs: use `IS NULL`, `COALESCE`, and note `NOT IN` fails with NULLs (use `NOT EXISTS`).
6. For aggregates, include every non-aggregated column in `GROUP BY`; check for row multiplication from one-to-many joins (aggregate in a subquery/CTE first).
7. Use bind parameters (`$1`, `?`, `:name`) for every value. Never concatenate user input.
8. Add deterministic `ORDER BY` with a unique tiebreaker, and `LIMIT`; for large pages prefer keyset pagination over big `OFFSET`.
9. For slow queries run `scripts/explain.sh ENGINE DB_TARGET 'SELECT ...' [--analyze]` (postgres, mysql, sqlite; rejects non-SELECT; local databases only; `-h` for usage) or run `EXPLAIN (ANALYZE, BUFFERS)` (Postgres) / `EXPLAIN ANALYZE` (MySQL) directly. Interpretation guide: "Reading an EXPLAIN" in `references/query-patterns.md`. Fix sequential scans on large tables, non-sargable filters (`WHERE f(col)=...`, leading `%`), and missing indexes.
10. If an index is needed → propose the `CREATE INDEX` statement (via database-migration), and name columns in the order of equality filters, then range, then sort.
11. Run only `SELECT` against real data. For writes, wrap in a transaction, run a matching `SELECT` first to count affected rows, and ask before executing on non-local databases.

## Verification
- Run the query on a dev/local database and compare row count and a few values with an independent check (a simpler query or known record).
- Show the `EXPLAIN` output summary for any query touching large tables.
- Confirm parameters are bound in the application code, not interpolated: run `scripts/find-sql-concat.sh <changed files>`; it must print `no concatenated SQL found`.

## Output
```
Query:
<final SQL, with parameters>
Returns: <row grain and columns>
Plan: <index/scan used, estimated vs actual rows>
Indexes needed: <none | statements>
Verified: <how, row count>
```

## Rules
- NEVER build SQL by string concatenation with user input.
- NEVER run UPDATE/DELETE/DDL without `WHERE` review, a transaction, and explicit user approval for non-local data.
- NEVER query production with expensive scans without asking.
- MUST use the dialect of the detected engine.
- MUST NOT guess column names; read the schema.

## Common mistakes
- `LEFT JOIN` with filter in `WHERE` turns it into an inner join → move the filter into `ON`.
- Counting after a one-to-many join gives inflated numbers → `COUNT(DISTINCT id)` or pre-aggregate.
- `NOT IN` with NULLs returns nothing → use `NOT EXISTS`.
- `OFFSET` on huge tables → keyset pagination.
- Function on an indexed column in `WHERE` → rewrite the condition to be sargable.
