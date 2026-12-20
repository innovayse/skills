---
name: data-analysis
description: Analyzes CSV, JSON, Excel or database extracts and reports verified findings. Use when asked to explore, clean, summarize, compare, find trends or outliers in a dataset, or produce a chart or table. Not for writing SQL for the app (sql-query) or app performance (performance).
---

# Data Analysis

Outcome: a clearly stated question is answered with numbers computed by code from the actual data, with assumptions and data quality issues listed.

## Inputs to collect
- Find the data: `ls -la` the given path; check size with `wc -l <file>` and `head -5 <file>`. Identify format by extension and content (CSV, TSV, JSON, JSONL, XLSX, Parquet).
- Before step 3, run `python3 scripts/profile-data.py <file>` (CSV, TSV, JSON, JSONL; stdlib only, read-only). It prints row and column counts, null counts, duplicates, type guesses, min/median/max, top values (masked for sensitive-looking columns) and date-format ambiguity. For Excel or Parquet, export to CSV or use the loaders in `references/analysis-recipes.md`.
- Detect tooling: `python3 -c "import pandas"`, `python3 --version`, `node --version`, `which duckdb sqlite3`. Use what exists; do not install packages unless asked.
- Ask the user only if the question is undefined or if a key definition changes the answer (metric meaning, date range, which column is the target). Otherwise state the assumption and proceed.

## Procedure
1. Restate the question as one measurable sentence, with metric, grouping and time range.
2. Load the data read-only. Never modify the source file; write outputs to a new path.
3. For code to load, clean, aggregate, join, plot (pandas, DuckDB, SQL, stdlib), read `references/analysis-recipes.md`. Profile: row count, column names and types, null count per column, duplicate rows, min/max of numeric and date columns, top values of categorical columns.
4. Clean in code, not by hand: parse dates with an explicit format, normalize whitespace and case, convert numeric strings, handle currency and thousands separators. Record every rule and the number of rows affected.
5. Handle missing values explicitly: drop or impute only if justified; report the count and the effect on results.
6. Check for outliers and impossible values (negatives, future dates, zeros); flag them, do not silently delete.
7. Compute the answer: aggregations, groupings, joins (verify row counts before and after each join), comparisons, percent change with the base stated. Use a script file when more than a few lines; keep it rerunnable.
8. Run the pre-report checks in `references/validation-checklist.md` (pitfall table, wording guide, report assembly). Sanity-check: totals match the source (sum of groups equals overall sum), percentages sum to 100 where expected, sample 3 rows by hand against results.
9. If a visualization helps → choose the simplest chart (line for time, bar for categories, scatter for relationships); label axes and units; save to a file.
10. Separate observation from interpretation. State correlation as correlation. State sample size next to any rate or average.
11. If the dataset has sensitive personal fields → do not print raw values; aggregate or mask them.

## Verification
- Rerun the script from scratch and confirm identical numbers.
- Confirm row counts: input rows, rows after cleaning, rows used, and the difference explained.
- Confirm each reported number appears in the script output; copy values, do not retype from memory.

## Output
```
Question: <one sentence>
Data: <file>, <rows> rows x <cols> columns, <date range>
Cleaning: <rule> - <rows affected> (one line each)
Findings:
1. <finding with number and base>
2. ...
Caveats: <missing data, outliers, assumptions, small samples>
Files: <script path>, <output/chart paths>
```

## Rules
- MUST compute every number with code from the data; NEVER estimate or fabricate values.
- MUST NOT overwrite or modify the source data.
- MUST report excluded rows and why.
- NEVER claim causation from correlation.
- NEVER expose personal data, secrets or credentials found in the dataset.
- NEVER present results without sample size and time range.
- Keep scripts outside the repo source tree unless the user wants them committed.

## Common mistakes
- Averaging percentages → compute from summed numerators and denominators.
- Joining without checking key uniqueness → check duplicates first; compare row counts after.
- Treating nulls as zeros → report and handle nulls explicitly.
- Parsing dates ambiguously (DD/MM vs MM/DD) → confirm the format from the data and state it.
- Reporting a chart without the underlying numbers → include the table.
