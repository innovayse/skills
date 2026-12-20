# Query patterns and fixes

Open at procedure steps 4-10 for non-trivial queries.

## Pick the right shape
| Question | Pattern |
|---|---|
| Rows in A with no match in B | `WHERE NOT EXISTS (SELECT 1 FROM b WHERE b.a_id = a.id)` |
| Rows in A with at least one match | `WHERE EXISTS (...)` (not `JOIN` + `DISTINCT`) |
| Latest row per group | `ROW_NUMBER() OVER (PARTITION BY g ORDER BY ts DESC, id DESC) = 1` in a CTE; Postgres alt: `DISTINCT ON (g) ... ORDER BY g, ts DESC` |
| Top N per group | same window, `<= N` |
| Running total | `SUM(x) OVER (ORDER BY ts, id ROWS UNBOUNDED PRECEDING)` |
| Compare to previous row | `LAG(x) OVER (PARTITION BY g ORDER BY ts)` |
| Conditional count | `COUNT(*) FILTER (WHERE c)` (PG) or `SUM(CASE WHEN c THEN 1 ELSE 0 END)` |
| Pivot few known values | conditional aggregates, one per column |
| Dedupe | `ROW_NUMBER()` partition by key, delete where rn > 1 (run as SELECT first) |
| Existence flag | `EXISTS` in SELECT list, not `COUNT(*) > 0` |

## Row multiplication
Joining orders (1) to items (N) then `SUM(orders.total)` counts each order N times.
Fix: aggregate the many-side in a CTE first, then join one row per key.
```sql
WITH item_totals AS (
  SELECT order_id, SUM(qty * unit_price) AS items_total
  FROM order_items GROUP BY order_id
)
SELECT o.id, o.customer_id, COALESCE(t.items_total, 0) AS items_total
FROM orders o
LEFT JOIN item_totals t ON t.order_id = o.id
WHERE o.created_at >= $1 AND o.created_at < $2
ORDER BY o.created_at, o.id
LIMIT 50;
```

## Keyset pagination
```sql
-- page 1
SELECT id, created_at, title FROM posts ORDER BY created_at DESC, id DESC LIMIT 20;
-- next page: pass last row's values
SELECT id, created_at, title FROM posts
WHERE (created_at, id) < ($1, $2)
ORDER BY created_at DESC, id DESC LIMIT 20;
```
Needs index on `(created_at DESC, id DESC)`. MySQL/SQLite row-value support varies; expand to `created_at < $1 OR (created_at = $1 AND id < $2)`.

## Sargable rewrites
| Slow | Fast |
|---|---|
| `WHERE DATE(created_at) = '2024-05-01'` | `WHERE created_at >= '2024-05-01' AND created_at < '2024-05-02'` |
| `WHERE LOWER(email) = $1` | expression index on `LOWER(email)`, or store normalized column |
| `WHERE name LIKE '%foo'` | trigram/full-text index, or redesign search |
| `WHERE col + 1 = 10` | `WHERE col = 9` |
| `WHERE col::text = '5'` (cast on column) | cast the parameter instead |
| `OR` across different columns | `UNION ALL` of two indexed queries |
| `IN (subquery)` on big sets | `EXISTS` or join |

## Reading an EXPLAIN
- Big table + `Seq Scan` / `type: ALL` / `SCAN TABLE` with a selective filter = missing or unusable index.
- Estimated rows far from actual (10x+) = stale stats; run `ANALYZE` (PG) / `ANALYZE TABLE` (MySQL).
- `Sort` with disk spill, `Rows Removed by Filter` huge, `Nested Loop` with large outer = rewrite or index.
- Many `Buffers: shared read` = cold cache or missing index.
- Compare cost/time before and after on the same data; report both.

## Index design
Order columns: equality filters, then range filter, then sort columns. Add `INCLUDE`/covering columns only when it removes table lookups. Partial index (`WHERE deleted_at IS NULL`) when queries always filter that way. Each index slows writes: do not add one for a query that runs rarely.

## Safe write procedure
1. `SELECT count(*) ... WHERE <same predicate>`; confirm expected number.
2. `BEGIN;` run the UPDATE/DELETE with `RETURNING`/row count; check count equals step 1.
3. `ROLLBACK` first on any doubt; `COMMIT` only after the user approves on non-local data.
