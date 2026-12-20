# Validation and reporting checklist

Open this file at Procedure steps 8-11 and before writing the final report.

## Pre-report checks (all must be answered)
| Check | How | Pass condition |
|---|---|---|
| Row accounting | input rows - dropped (by reason) = rows used | difference fully explained |
| Totals reconcile | sum of groups vs overall sum | equal within rounding |
| Percent parts | shares per group | sum to 100% (or explain why not) |
| Join integrity | key uniqueness, row count before/after | no unexplained growth or loss |
| Hand sample | pick 3 source rows, recompute the metric manually | matches the script |
| Rerun | execute script again from scratch | identical numbers |
| Date range | min/max date used | stated in report; partial periods flagged |
| Units | currency, time zone, scale (thousands vs units) | stated next to numbers |
| Sample size | n beside every rate, average, percentage | present; flag n below 30 |
| Sensitive data | scan columns for personal fields | aggregated or masked |

## Pitfall table
| Pitfall | Symptom | Fix |
|---|---|---|
| Mean of percentages | wrong rate | sum numerators and denominators |
| Simpson's paradox | trend flips when grouped | check segments before concluding |
| Survivorship / selection | dataset only contains successes | state the filter that created the data |
| Partial last period | last month looks like a drop | exclude or label incomplete period |
| Time zones | counts shift at day boundaries | convert to one zone, state it |
| Duplicate rows vs duplicate keys | inflated totals | decide which key defines a record |
| Nulls as zero | averages too low | exclude nulls and report count |
| Mixed units or currencies | impossible magnitudes | normalize, document rates and date |
| Outlier dominates mean | mean far from median | report median and mean, show effect of removal |
| Multiple comparisons | many cuts, one "significant" | state how many cuts were examined |
| Correlation as cause | "X drives Y" | say "associated with"; list confounders you cannot rule out |

## Wording guide
- Observation: "Revenue in Q3 was 1.2M (n = 4,310 orders, 2024-07-01 to 2024-09-30), up 8.1% from Q2 (1.11M)."
- Interpretation, labeled: "Possible reason: the August promotion; the data has no promotion field, so this is untested."
- Never: "caused", "proves", "will" without a design or test that supports it.
- Numbers: copy from script output; keep the same rounding everywhere.

## Report assembly
1. Question, one sentence.
2. Data: file, rows x columns, date range, source of truth.
3. Cleaning: one line per rule with rows affected.
4. Findings: numbered, each with the number, its base and sample size.
5. Table behind each chart (or the chart file path plus CSV path).
6. Caveats: missing data share, outliers, assumptions made where the user did not specify, what was not checked.
7. Files: script path, output paths.

## Sensitive data handling
Columns named like email, phone, name, address, ID numbers, card or account numbers: never print raw rows; show counts, aggregates or masked forms (`a***@d***.com`). Do not copy such columns into outputs unless the user asks. Do not write raw extracts to shared or tracked locations.

## Assumption log template
```
Assumption: <statement>   Why: <ambiguity>   Impact if wrong: <which numbers change>
```
Include every assumption you made instead of asking, with its impact.
