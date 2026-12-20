# Analysis recipes (pandas, DuckDB, SQL, stdlib)

Open this file at Procedure steps 3-8 of SKILL.md when you need code. Check tooling first: `python3 -c "import pandas"`, `which duckdb sqlite3`. Use what exists; do not install unless asked. Write scripts to a separate directory (not the repo source tree) and read the source file read-only.

## Load
```python
import pandas as pd
df = pd.read_csv(path, dtype=str, keep_default_na=False)   # load as text first, convert explicitly
df = pd.read_excel(path, sheet_name=None)                   # dict of all sheets; needs openpyxl
df = pd.read_json(path, lines=True)                         # JSONL
df = pd.read_parquet(path)                                  # needs pyarrow
```
DuckDB without pandas: `duckdb -c "SELECT * FROM read_csv_auto('f.csv') LIMIT 5"`; works on CSV, JSON, Parquet. sqlite3 CSV: `.mode csv` then `.import f.csv t`.

## Profile
```python
print(df.shape)
print(df.isna().sum())
print(df.duplicated().sum())
print(df.describe(include="all").T)
for c in df.select_dtypes("object"): print(c, df[c].value_counts().head(5).to_dict())
```

## Clean (record rows affected for each rule)
```python
before = len(df)
df["amount"] = pd.to_numeric(df["amount"].str.replace(r"[,$]", "", regex=True), errors="coerce")
bad = df["amount"].isna().sum()                          # report this number
df["date"] = pd.to_datetime(df["date"], format="%d/%m/%Y", errors="coerce")
df["name"] = df["name"].str.strip().str.lower()
df = df.drop_duplicates(subset=["id"])                   # state the key and the count removed
print(before, len(df))
```
Always pass an explicit `format=`. Count `errors="coerce"` failures; do not hide them.

## Aggregate and compare
```python
g = df.groupby("segment").agg(n=("id", "count"), total=("amount", "sum"))
g["avg"] = g["total"] / g["n"]                           # ratio of sums, not mean of means
assert abs(g["total"].sum() - df["amount"].sum()) < 1e-6 # groups reconcile to overall
```
Percent change: `(new - old) / old`, state both bases. Time series: `df.set_index("date").resample("MS")["amount"].sum()`. Share: `x / x.sum()` and check it sums to 1.

## Joins
```python
assert right["key"].is_unique, "right side has duplicate keys"
m = left.merge(right, on="key", how="left", validate="m:1", indicator=True)
print(len(left), len(m), m["_merge"].value_counts().to_dict())   # row count must equal left; report unmatched
```

## Outliers
IQR: `q1,q3 = s.quantile([.25,.75]); lo,hi = q1-1.5*(q3-q1), q3+1.5*(q3-q1)`. Flag and report counts; present results with and without them when they change conclusions.

## Charts (matplotlib)
```python
ax = series.plot(kind="line", marker="o")      # line: time; bar: categories; scatter: relationships
ax.set_xlabel("Month"); ax.set_ylabel("Revenue (USD)"); ax.set_title("Revenue by month, 2024")
ax.figure.tight_layout(); ax.figure.savefig(out_png, dpi=150)
```
Axis labels with units, title with period, bars start at zero, no dual axes without a reason. Save the table behind the chart as CSV next to the image.

## SQL equivalents (DuckDB / SQLite)
```sql
SELECT segment, COUNT(*) n, SUM(amount) total, SUM(amount)*1.0/COUNT(*) avg
FROM t GROUP BY segment ORDER BY total DESC;
SELECT COUNT(*) - COUNT(DISTINCT id) AS dup_ids FROM t;
SELECT COUNT(*) FROM t WHERE amount IS NULL;
```

## Stdlib fallback (no pandas)
```python
import csv, collections, statistics
with open(path, newline="", encoding="utf-8-sig") as f: rows = list(csv.DictReader(f))
tot = collections.defaultdict(float)
for r in rows: tot[r["segment"]] += float(r["amount"].replace(",", ""))
```
`scripts/profile-data.py` covers profiling for CSV/TSV/JSON/JSONL with no dependencies.

## Reproducibility
Single script file, inputs by path argument, outputs to a named folder, seed any sampling (`random_state=0`), print every reported number with its label. Run it twice and diff the output.
