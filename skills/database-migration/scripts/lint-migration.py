#!/usr/bin/env python3
"""Flag risky statements in SQL or code-based migration files (heuristic, read-only)."""
import re, sys

RULES = [
    ("ERROR", r"\bDROP\s+(TABLE|COLUMN|SCHEMA|DATABASE)\b", "destructive drop: needs confirmed backup, approval, and expand-contract (code must stop reading it first)"),
    ("ERROR", r"\bTRUNCATE\b", "truncate removes all rows"),
    ("ERROR", r"\bDELETE\s+FROM\s+\w+\s*;", "DELETE without WHERE"),
    ("ERROR", r"\bUPDATE\s+\w+\s+SET\b(?![^;]*\bWHERE\b)[^;]*;", "UPDATE without WHERE: batch by key range instead of one big update"),
    ("WARN", r"\bADD\s+(COLUMN\s+)?[\w\"`]+\s+[\w\(\), ]+\bNOT\s+NULL\b(?![^;]*\bDEFAULT\b)", "NOT NULL column without DEFAULT fails or locks on populated tables: add nullable, backfill, enforce later"),
    ("WARN", r"\bSET\s+NOT\s+NULL\b", "SET NOT NULL scans the table under lock (Postgres: add CHECK ... NOT VALID, VALIDATE, then SET NOT NULL)"),
    ("WARN", r"\bCREATE\s+(UNIQUE\s+)?INDEX\b(?!\s+CONCURRENTLY)(?!\s+IF\s+NOT\s+EXISTS\s+CONCURRENTLY)", "non-concurrent index build blocks writes (Postgres: CONCURRENTLY, outside a transaction; MySQL: ALGORITHM=INPLACE, LOCK=NONE)"),
    ("WARN", r"\bADD\s+(CONSTRAINT\s+\w+\s+)?FOREIGN\s+KEY\b(?![^;]*NOT\s+VALID)", "FK validation locks large tables (Postgres: NOT VALID then VALIDATE CONSTRAINT)"),
    ("WARN", r"\bALTER\s+(COLUMN\s+)?[\w\"`]+\s+(SET\s+DATA\s+)?TYPE\b|\bMODIFY\s+(COLUMN\s+)?\w+", "column type change may rewrite the table"),
    ("WARN", r"\bRENAME\s+(COLUMN|TO)\b|\bRENAME\s+TABLE\b", "rename breaks running code: use expand-contract"),
    ("WARN", r"\b(password|secret|token|api_key)\b\s*[=:]\s*['\"][^'\"]+['\"]", "possible secret literal in migration"),
    ("INFO", r"\bINSERT\s+INTO\b|\bUPDATE\b", "data change mixed into migration: keep schema and data migrations separate"),
]


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print("Usage: lint-migration.py FILE [FILE ...]\n"
              "Flags destructive or lock-heavy statements. Exit 1 if any ERROR, 0 otherwise. Heuristic only: read the file too.")
        return 0 if argv else 2
    errors = 0
    for path in argv:
        try:
            text = open(path, encoding="utf-8", errors="replace").read()
        except OSError as e:
            print("%s: cannot read (%s)" % (path, e)); errors += 1; continue
        flat = re.sub(r"--[^\n]*", "", text)
        for level, pat, msg in RULES:
            for m in re.finditer(pat, flat, re.IGNORECASE | re.DOTALL):
                line = flat.count("\n", 0, m.start()) + 1
                print("%s %s:%d %s" % (level, path, line, msg))
                if level == "ERROR":
                    errors += 1
        has_down = re.search(r"\bdown\b|-- *\+?goose Down|def downgrade|DOWN\b|rollback|revert", text, re.IGNORECASE)
        if not has_down:
            print("WARN %s: no down/rollback section found: provide one or state the migration is irreversible" % path)
    print("result: %s" % ("errors found" if errors else "no blocking findings"))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
