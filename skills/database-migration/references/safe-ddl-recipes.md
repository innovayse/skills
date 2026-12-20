# Live-safe schema change recipes

Open at procedure step 4. Each recipe is a sequence of separate migrations/releases. Check the engine first.

## Add a required column
1. Migration A: `ALTER TABLE t ADD COLUMN c type NULL;` (PG 11+ and MySQL 8 add with constant DEFAULT instantly).
2. Release: code writes `c` on every insert/update.
3. Migration B (data): backfill in batches (below).
4. Migration C: enforce.
   - PG: `ALTER TABLE t ADD CONSTRAINT t_c_nn CHECK (c IS NOT NULL) NOT VALID;` -> `VALIDATE CONSTRAINT t_c_nn;` -> `ALTER COLUMN c SET NOT NULL;` -> drop the check.
   - MySQL: `ALTER TABLE t MODIFY c type NOT NULL, ALGORITHM=INPLACE, LOCK=NONE;` (verify support).

## Batched backfill
```sql
-- PG: repeat until 0 rows updated; each batch its own transaction
UPDATE t SET c = <expr>
WHERE id IN (SELECT id FROM t WHERE c IS NULL ORDER BY id LIMIT 5000);
```
Rules: key-ordered, bounded batch (1k-10k), sleep between batches on busy tables, idempotent (`WHERE c IS NULL`), progress logged. Run from a script/job, not inside a schema migration, when the table is large.

## Add an index
- PG: `CREATE INDEX CONCURRENTLY IF NOT EXISTS idx ON t (a, b);` Must run outside a transaction (framework flag: Rails `disable_ddl_transaction!`, Django `atomic = False`, Alembic `autocommit_block`, Knex `config.transaction = false`, Laravel `$withinTransaction = false`). A failed concurrent build leaves an INVALID index: `DROP INDEX CONCURRENTLY` and retry.
- MySQL: `ALTER TABLE t ADD INDEX idx (a,b), ALGORITHM=INPLACE, LOCK=NONE;`
- Unique index on existing data: first check duplicates with a `GROUP BY ... HAVING COUNT(*) > 1` select.

## Rename a column or table (expand-contract)
1. Add new column; keep old.
2. Release: write both, read old.
3. Backfill new from old.
4. Release: read new.
5. Release: stop writing old.
6. Later migration: drop old (irreversible; needs backup + approval).
Pure rename is safe only when no code runs during the change (maintenance window) or the app reads through a view/alias.

## Change a column type
Add new column of the target type -> dual write -> backfill -> switch reads -> drop old. Avoid in-place `ALTER TYPE` on big tables (full rewrite + lock). Widening varchar length or int->bigint may still rewrite on some engines: check docs for the version.

## Drop a column or table
1. Release that removes all code references; confirm via grep and logs.
2. Wait one full deploy cycle.
3. Confirm backup exists. Write down-migration that re-adds the column (data not restored).
4. Migration with the drop. Report as irreversible.

## Foreign keys
- PG: `ADD CONSTRAINT fk FOREIGN KEY (c) REFERENCES p(id) NOT VALID;` then `VALIDATE CONSTRAINT fk;` (does not block writes).
- Index the referencing column or deletes on the parent will scan.
- Choose `ON DELETE` deliberately (RESTRICT default-safe; CASCADE only when children are owned).

## Lock safety (PG)
Set `SET lock_timeout = '5s';` at the top of DDL migrations so they fail fast instead of queueing behind long transactions and blocking everyone. Retry on timeout.

## Enums and defaults
- PG: `ALTER TYPE ... ADD VALUE` cannot run inside a transaction on old versions and values cannot be removed; prefer a lookup table or text + CHECK.
- Changing a DEFAULT affects only new rows; backfill old rows separately.

## Data migrations
Separate file from schema changes. Idempotent, batched, logged, with a count check before and after. Never depend on application models that may change later; use raw SQL or frozen model snapshots inside the migration.
