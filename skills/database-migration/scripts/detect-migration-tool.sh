#!/usr/bin/env bash
# Detect the migration tool, migration directory, latest migrations and the status command to run.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "Usage: detect-migration-tool.sh [project-dir]"
  echo "Prints detected tools, migration dirs, 2 latest files per dir and the suggested status/create commands. Read-only."
  exit 0
fi
cd "${1:-.}"
has() { [ -e "$1" ]; }
dep() { grep -qiE "\"$1\"|^$1[=<>~ ]|^$1\$|\"$1/" package.json composer.json requirements*.txt pyproject.toml Pipfile go.mod Cargo.toml 2>/dev/null; }
found=0
say() { found=1; printf 'TOOL: %s\n  status: %s\n  create: %s\n' "$1" "$2" "$3"; }
{ has prisma/schema.prisma || dep prisma; } && say prisma "npx prisma migrate status" "npx prisma migrate dev --create-only --name <name>"
{ has drizzle.config.ts || has drizzle.config.js || dep drizzle-orm; } && say drizzle "npx drizzle-kit check" "npx drizzle-kit generate"
{ has knexfile.js || has knexfile.ts || dep knex; } && say knex "npx knex migrate:status" "npx knex migrate:make <name>"
dep typeorm && say typeorm "npx typeorm migration:show -d <datasource>" "npx typeorm migration:generate -d <datasource> <path>"
dep sequelize && say sequelize "npx sequelize-cli db:migrate:status" "npx sequelize-cli migration:generate --name <name>"
{ has artisan || dep "laravel/framework"; } && say laravel "php artisan migrate:status" "php artisan make:migration <name>"
{ has alembic.ini || dep alembic; } && say alembic "alembic current && alembic check" "alembic revision --autogenerate -m '<name>'"
{ has manage.py; } && say django "python manage.py showmigrations" "python manage.py makemigrations --name <name>"
{ dep goose || has db/migrations; } && say goose-or-sql-dir "goose status" "goose create <name> sql"
dep golang-migrate && say golang-migrate "migrate -path <dir> -database \$DATABASE_URL version" "migrate create -ext sql -dir <dir> -seq <name>"
{ dep diesel || has diesel.toml; } && say diesel "diesel migration list" "diesel migration generate <name>"
{ has db/migrate && has Gemfile; } && say rails "bin/rails db:migrate:status" "bin/rails generate migration <Name>"
{ has flyway.conf || has db/migration; } && say flyway "flyway info" "create V<next>__<name>.sql"
[ "$found" = 1 ] || echo "no known migration tool detected; look for a migrations folder manually"
echo "---- migration directories (2 newest files each)"
for d in prisma/migrations drizzle migrations db/migrate db/migrations db/migration database/migrations alembic/versions migrations/versions src/migrations; do
  if [ -d "$d" ]; then
    echo "$d:"
    ls -1t "$d" 2>/dev/null | head -2 | sed 's/^/  /'
  fi
done
find . -maxdepth 3 -type d -name migrations -not -path '*/node_modules/*' -not -path './.git/*' 2>/dev/null | head -5 | sed 's/^/also: /'
echo "---- engine hints"
grep -rhoiE "(postgres(ql)?|mysql|mariadb|sqlite|mssql|sqlserver)" .env.example docker-compose*.yml prisma/schema.prisma 2>/dev/null | tr 'A-Z' 'a-z' | sort | uniq -c | sort -rn | head -3 || true
