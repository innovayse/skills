# SQL dialect differences

Open when the detected engine is not obvious, or when porting a query. Always write in the detected engine's dialect.

## Quick table
| Need | PostgreSQL | MySQL/MariaDB | SQLite | SQL Server |
|---|---|---|---|---|
| Bind param | `$1` | `?` | `?` / `:name` | `@p1` |
| Quote identifier | `"col"` | `` `col` `` | `"col"` | `[col]` |
| Limit rows | `LIMIT n OFFSET m` | `LIMIT m, n` or `LIMIT n OFFSET m` | `LIMIT n OFFSET m` | `OFFSET m ROWS FETCH NEXT n ROWS ONLY` (needs ORDER BY) |
| String concat | `a \|\| b` | `CONCAT(a,b)` | `a \|\| b` | `CONCAT(a,b)` or `+` |
| Case-insensitive match | `ILIKE` | `LIKE` (collation-dependent) | `LIKE` (ASCII only) | `LIKE` (collation) |
| Current time | `now()` | `NOW()` | `datetime('now')` | `SYSDATETIME()` |
| Date truncate | `date_trunc('day', ts)` | `DATE(ts)` | `date(ts)` | `CAST(ts AS date)` |
| Upsert | `INSERT ... ON CONFLICT (k) DO UPDATE SET c = EXCLUDED.c` | `INSERT ... ON DUPLICATE KEY UPDATE c = VALUES(c)` | `INSERT ... ON CONFLICT(k) DO UPDATE SET c = excluded.c` | `MERGE` |
| Return written rows | `RETURNING *` | not supported (MariaDB 10.5+ has it for INSERT/DELETE) | `RETURNING` (3.35+) | `OUTPUT` |
| JSON field | `col->>'k'`, `col @> '{}'` | `col->>'$.k'`, `JSON_EXTRACT` | `json_extract(col,'$.k')` | `JSON_VALUE(col,'$.k')` |
| Boolean | `true/false` | `1/0` | `1/0` | `1/0` (`bit`) |
| Aggregate to list | `string_agg(c, ',')` | `GROUP_CONCAT(c)` | `group_concat(c)` | `STRING_AGG(c, ',')` |
| Explain | `EXPLAIN (ANALYZE, BUFFERS)` | `EXPLAIN ANALYZE` / `FORMAT=JSON` | `EXPLAIN QUERY PLAN` | `SET STATISTICS IO, TIME ON` / actual plan |
| Non-blocking index build | `CREATE INDEX CONCURRENTLY` | `ALGORITHM=INPLACE, LOCK=NONE` | n/a | `WITH (ONLINE = ON)` (edition-dependent) |

## Behaviors that change results
- MySQL: `GROUP BY` with non-aggregated columns allowed only if `ONLY_FULL_GROUP_BY` is off; assume it is on.
- MySQL: default collations are case-insensitive; Postgres `=` is case-sensitive.
- NULL ordering: Postgres puts NULLs last on ASC, MySQL first. Use `NULLS LAST` (PG) or `ORDER BY col IS NULL, col` (MySQL).
- Integer division: PG/SQLite/SQL Server truncate on ints; MySQL `/` returns decimal (`DIV` for integer).
- SQLite: dynamic typing; `COUNT(*)` fine, but type affinity can sort numbers as text when stored as text.
- Time zones: Postgres `timestamptz` stores UTC; MySQL `DATETIME` has no zone, `TIMESTAMP` converts to session zone. State the zone assumption in output.
- Postgres has no `SELECT TOP`; SQL Server has no `LIMIT`.
