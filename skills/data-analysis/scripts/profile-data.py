#!/usr/bin/env python3
"""Profile a CSV/TSV/JSON/JSONL file using only the standard library. Read-only.

Prints rows, columns, inferred types, null counts, uniques, min/max, top values,
duplicate rows and date-format hints. Raw values of columns whose names look
sensitive are masked.
"""
import csv, json, re, sys, collections, datetime

USAGE = """Usage: profile-data.py <file> [--top N] [--max-rows N]
Formats: .csv .tsv .json (array of objects) .jsonl/.ndjson
Read-only. Excel/Parquet: export to CSV first or use pandas (see references/analysis-recipes.md)."""

SENSITIVE = re.compile(r"(email|phone|ssn|passport|password|token|secret|card|iban|address|name)", re.I)
NULLS = {"", "na", "n/a", "null", "none", "nan", "-"}
DATE_FORMATS = ["%Y-%m-%d", "%d/%m/%Y", "%m/%d/%Y", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%d %H:%M:%S", "%d.%m.%Y", "%Y/%m/%d"]


def load(path, max_rows):
    low = path.lower()
    rows = []
    if low.endswith((".jsonl", ".ndjson")):
        with open(path, encoding="utf-8-sig") as f:
            for i, line in enumerate(f):
                if i >= max_rows:
                    break
                if line.strip():
                    rows.append(json.loads(line))
    elif low.endswith(".json"):
        data = json.load(open(path, encoding="utf-8-sig"))
        if isinstance(data, dict):
            lists = [v for v in data.values() if isinstance(v, list)]
            data = lists[0] if lists else [data]
        rows = [r for r in data[:max_rows]]
    else:
        with open(path, newline="", encoding="utf-8-sig") as f:
            sample = f.read(8192)
            f.seek(0)
            try:
                dialect = csv.Sniffer().sniff(sample, delimiters=",;\t|")
            except csv.Error:
                dialect = csv.excel_tab if low.endswith(".tsv") else csv.excel
            for i, r in enumerate(csv.DictReader(f, dialect=dialect)):
                if i >= max_rows:
                    break
                rows.append(r)
    return [r if isinstance(r, dict) else {"value": r} for r in rows]


def is_null(v):
    return v is None or (isinstance(v, str) and v.strip().lower() in NULLS)


def to_num(v):
    if isinstance(v, bool):
        return None
    if isinstance(v, (int, float)):
        return float(v)
    s = str(v).strip().replace(",", "").replace("$", "").replace("%", "")
    try:
        return float(s)
    except ValueError:
        return None


def date_fmt(v):
    s = str(v).strip()
    ok = []
    for fmt in DATE_FORMATS:
        try:
            datetime.datetime.strptime(s, fmt)
            ok.append(fmt)
        except ValueError:
            pass
    return ok


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(USAGE)
        return 0
    path = args[0]
    top = int(args[args.index("--top") + 1]) if "--top" in args else 5
    max_rows = int(args[args.index("--max-rows") + 1]) if "--max-rows" in args else 1_000_000
    rows = load(path, max_rows)
    if not rows:
        print("No rows found")
        return 1
    cols = list(dict.fromkeys(k for r in rows for k in r))
    print(f"File: {path}\nRows: {len(rows)}  Columns: {len(cols)}")
    dup = len(rows) - len({json.dumps(r, sort_keys=True, default=str) for r in rows})
    print(f"Exact duplicate rows: {dup}")
    for c in cols:
        vals = [r.get(c) for r in rows]
        nn = [v for v in vals if not is_null(v)]
        nulls = len(vals) - len(nn)
        print(f"\n[{c}]")
        print(f"  non-null: {len(nn)}  null/blank: {nulls} ({100*nulls/len(vals):.1f}%)  unique: {len(set(map(str, nn)))}")
        if not nn:
            continue
        nums = [to_num(v) for v in nn]
        numeric_share = sum(n is not None for n in nums) / len(nn)
        dfmts = collections.Counter(f for v in nn[:500] for f in date_fmt(v))
        sensitive = bool(SENSITIVE.search(c))
        if numeric_share > 0.95:
            ns = [n for n in nums if n is not None]
            ns_sorted = sorted(ns)
            mean = sum(ns) / len(ns)
            print(f"  type: numeric  min {ns_sorted[0]:g}  median {ns_sorted[len(ns)//2]:g}  mean {mean:.4g}  max {ns_sorted[-1]:g}")
            neg = sum(1 for n in ns if n < 0)
            zero = sum(1 for n in ns if n == 0)
            if neg or zero:
                print(f"  note: negatives {neg}, zeros {zero}")
            if len(ns) > 3 and isinstance(nn[0], str) and any(re.search(r"[,$%]", str(v)) for v in nn[:50]):
                print("  note: numbers stored as text with separators/symbols; clean before computing")
        elif dfmts and max(dfmts.values()) >= 0.8 * min(len(nn), 500):
            fm = [f for f, n in dfmts.most_common() if n >= 0.8 * min(len(nn), 500)]
            ds = sorted(str(v) for v in nn)
            print(f"  type: date-like  candidate formats: {fm}  lexical-min {ds[0]}  lexical-max {ds[-1]} (text order; parse dates for true range)")
            if len(fm) > 1:
                print("  WARN: ambiguous day/month order; confirm from data (any value with first part > 12)")
        else:
            print("  type: text/categorical")
            if sensitive:
                print("  top values: masked (column name looks sensitive)")
            else:
                for v, n in collections.Counter(map(str, nn)).most_common(top):
                    print(f"  top: {v[:40]!r} x{n}")
            ws = sum(1 for v in nn if isinstance(v, str) and v != v.strip())
            if ws:
                print(f"  note: {ws} values with leading/trailing whitespace")
    return 0


if __name__ == "__main__":
    sys.exit(main())
