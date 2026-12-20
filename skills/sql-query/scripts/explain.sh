#!/usr/bin/env bash
# Run EXPLAIN for a SELECT on postgres, mysql or sqlite. Refuses anything that is not a single SELECT/WITH.
set -euo pipefail
usage() {
  cat <<U
Usage: explain.sh ENGINE DB_TARGET 'SELECT ...' [--analyze]
  ENGINE     postgres | mysql | sqlite
  DB_TARGET  postgres: connection string or db name (psql arg); mysql: database name; sqlite: file path
Credentials come from the environment (PGPASSWORD, MYSQL_PWD, ~/.pgpass, ~/.my.cnf), never argv.
--analyze  actually executes the SELECT (EXPLAIN ANALYZE). Without it only the estimated plan is shown.
Only run against local/dev databases. Read-only: DML/DDL is rejected.
U
}
case "${1:-}" in -h|--help) usage; exit 0;; esac
[ $# -ge 3 ] || { usage; exit 2; }
engine="$1"; target="$2"; sql="$3"; analyze="${4:-}"
norm="$(printf '%s' "$sql" | tr '\n' ' ' | sed -e 's/^ *//' -e 's/; *$//')"
case "$norm" in *';'*) echo "refused: multiple statements"; exit 2;; esac
if ! printf '%s' "$norm" | grep -qiE '^(select|with) '; then echo "refused: only SELECT/WITH allowed"; exit 2; fi
if printf '%s' "$norm" | grep -qiE '\b(insert|update|delete|drop|alter|truncate|create|grant|merge|call|copy)\b'; then
  echo "refused: statement contains write/DDL keyword (CTE writes included)"; exit 2
fi
case "$engine" in
  postgres)
    command -v psql >/dev/null || { echo "psql not found"; exit 3; }
    if [ "$analyze" = "--analyze" ]; then pre="EXPLAIN (ANALYZE, BUFFERS)"; else pre="EXPLAIN"; fi
    psql "$target" -X -v ON_ERROR_STOP=1 -c "BEGIN READ ONLY;" -c "$pre $norm" -c "ROLLBACK;" ;;
  mysql)
    command -v mysql >/dev/null || { echo "mysql not found"; exit 3; }
    if [ "$analyze" = "--analyze" ]; then pre="EXPLAIN ANALYZE"; else pre="EXPLAIN"; fi
    mysql "$target" -e "$pre $norm" ;;
  sqlite)
    command -v sqlite3 >/dev/null || { echo "sqlite3 not found"; exit 3; }
    [ -f "$target" ] || { echo "sqlite file not found: $target"; exit 3; }
    sqlite3 -readonly "$target" "EXPLAIN QUERY PLAN $norm" ;;
  *) usage; exit 2;;
esac
