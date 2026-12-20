# Migration tool command reference

Open at procedure steps 2, 7 and the verification section. Run `scripts/detect-migration-tool.sh` first; use the tool it reports. Only run against local/disposable databases.

| Tool | Create | Apply | Roll back | Status / drift |
|---|---|---|---|---|
| Prisma | `npx prisma migrate dev --create-only --name x` | `npx prisma migrate dev` (local) / `migrate deploy` (CI/prod) | no down; write a new forward migration or `migrate resolve --rolled-back` | `npx prisma migrate status`; `npx prisma migrate diff --from-migrations prisma/migrations --to-schema-datamodel prisma/schema.prisma --shadow-database-url ...` |
| Drizzle | `npx drizzle-kit generate` | `npx drizzle-kit migrate` | no down; forward fix | `npx drizzle-kit check` |
| Knex | `npx knex migrate:make x` | `npx knex migrate:latest` | `npx knex migrate:rollback` | `npx knex migrate:status` |
| TypeORM | `npx typeorm migration:generate -d src/data-source.ts src/migrations/X` | `npx typeorm migration:run -d ...` | `npx typeorm migration:revert -d ...` | `npx typeorm migration:show -d ...` |
| Sequelize | `npx sequelize-cli migration:generate --name x` | `npx sequelize-cli db:migrate` | `npx sequelize-cli db:migrate:undo` | `db:migrate:status` |
| Laravel | `php artisan make:migration add_c_to_t_table` | `php artisan migrate` | `php artisan migrate:rollback --step=1` | `php artisan migrate:status`; preview SQL: `php artisan migrate --pretend` |
| Alembic | `alembic revision --autogenerate -m "x"` | `alembic upgrade head` | `alembic downgrade -1` | `alembic current`, `alembic check`, `alembic upgrade head --sql` |
| Django | `python manage.py makemigrations --name x` | `python manage.py migrate` | `python manage.py migrate app <previous>` | `showmigrations`, `makemigrations --check --dry-run`, `sqlmigrate app 0007` |
| Rails | `bin/rails g migration AddCToT c:string` | `bin/rails db:migrate` | `bin/rails db:rollback STEP=1` | `bin/rails db:migrate:status` |
| goose | `goose -dir migrations create x sql` | `goose up` | `goose down` | `goose status` |
| golang-migrate | `migrate create -ext sql -dir migrations -seq x` | `migrate -path migrations -database "$DATABASE_URL" up` | `... down 1` | `... version` |
| Diesel | `diesel migration generate x` | `diesel migration run` | `diesel migration revert` | `diesel migration list` |
| Flyway | new file `V<n>__x.sql` | `flyway migrate` | undo needs Teams edition; write a forward fix | `flyway info`, `flyway validate` |

## Disposable database setup
- Postgres: `docker run --rm -d -p 55432:5432 -e POSTGRES_PASSWORD=dev --name mig-test postgres:16` then point the local env var at `postgres://postgres:dev@localhost:55432/postgres`. Stop only the container you started (`docker stop mig-test`).
- MySQL: same pattern with `mysql:8` and `MYSQL_ROOT_PASSWORD`.
- SQLite: use a copy of the dev file in a temp directory.
Never reuse a connection string from a `.env` that points at a shared host; check the hostname first.

## Up / down / up routine
1. Seed a few rows in the affected tables.
2. Apply up; inspect schema (`\d t`, `SHOW CREATE TABLE t`, `.schema t`); verify rows survived.
3. Apply down; confirm schema equals the pre-migration schema.
4. Apply up again; confirm same result.
5. Run the tool's drift check; run project build/typecheck.
6. Run `scripts/lint-migration.py <file>`; resolve every ERROR and justify each WARN in the report.

## Deploy order
| Change | Order |
|---|---|
| Add nullable column/table/index | migration first, then code |
| Add NOT NULL / constraint | code writing the value first, backfill, then migration |
| Remove column/table | code first, migration in a later release |
| Rename | expand-contract across 3+ releases |
