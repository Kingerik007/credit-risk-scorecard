# Tableau Public dashboard — build guide

Title suggestion: **"Credit Risk Scorecard — Who Gets Approved, and Why"**

All files are in this folder. `scored_applications.csv` is the test set (61,503 applicants), one row each.

## Data sources
| File | Grain | Use |
|---|---|---|
| `scored_applications.csv` | one row per applicant | score distribution, decision mix, filters |
| `gains_table.csv` | 10 risk deciles | rank-ordering chart |
| `cutoff_analysis.csv` | approval rate 50–100% in 2.5% steps | trade-off / profit curve |
| `fairness_report.csv` | gender & age groups | adverse impact ratio |
| `model_metrics.csv` | model × dataset × metric | KPI tiles / comparison |
| `reason_codes_examples.csv` | 20 declined applicants | reason-code table |
| `scorecard_points.csv` | feature × bin | "how the score is built" table |

## Layout (1200 × 900)
**Row 1 — KPI tiles (from `model_metrics.csv`, dataset = test):**
Scorecard Gini 0.494 · LightGBM Gini 0.553 · Approved-book default rate 6.6% (vs 8.1%) · Defaulters stopped 22%

**Row 2 — left: Score distribution.** Histogram of `score` (bin size 5), colour = `outcome`, reference lines at **521** (decline | refer) and **537** (refer | approve).  
**Row 2 — right: Rank-ordering.** Bar = `default_rate` by `risk_decile_lgbm`, line on the same axis is not needed — add a label with `cum_share_of_defaults` on decile 1–3.

**Row 3 — left: Cut-off trade-off.** Line chart from `cutoff_analysis.csv`: x = `approval_rate`, y = `profit_mn`. Second sheet (not dual axis): y = `bad_rate_approved`. Add a parameter "Approval rate" (0.50–1.00, step 0.025) and highlight the selected point → interactive what-if.  
**Row 3 — right: Fairness.** Bar = `AIR` by `group`, reference line at **0.80**, colour bars below 0.80 differently.

**Row 4 — Decision explorer.** Table of `reason_codes_examples.csv` (applicant, score, PD, reasons 1–4).

## Filters (apply to all sheets using `scored_applications.csv`)
`NAME_CONTRACT_TYPE`, `NAME_INCOME_TYPE`, `age_band`, `decision`

## Calculated fields
- `Default rate` = `SUM([TARGET]) / COUNT([SK_ID_CURR])`
- `Approval rate` = `SUM(IF [decision] <> "Decline" THEN 1 ELSE 0 END) / COUNT([SK_ID_CURR])`

## Tips
- Keep one accent colour for "Defaulted" and a neutral one for "Repaid"; use the same two everywhere.
- Put the four-line limitation note (random split, bureau-score dependence, illustrative margin) in a small text box at the bottom — reviewers notice.
