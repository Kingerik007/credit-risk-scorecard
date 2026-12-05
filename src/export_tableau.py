"""Export flat CSV extracts for the Tableau Public dashboard.

Run from the repo root:  python src/export_tableau.py
Reads ../features and ../models outputs of Notebooks 02-04, writes ./tableau/*.csv
"""
import json
import os
import pickle

import numpy as np
import pandas as pd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FEAT, MOD, OUT = (os.path.join(ROOT, d) for d in ("features", "models", "tableau"))
os.makedirs(OUT, exist_ok=True)
ID, Y = "SK_ID_CURR", "TARGET"

summary = json.load(open(os.path.join(MOD, "model_summary.json")))
dec = summary["decision"]

# ---------- 1. one row per test applicant ----------
test = pd.read_parquet(os.path.join(FEAT, "test.parquet"))
scored = pd.read_parquet(os.path.join(MOD, "scored_test.parquet")).drop(columns=Y)
fair = pd.read_parquet(os.path.join(FEAT, "fairness_attributes.parquet"))[[ID, "CODE_GENDER"]]
df = test.merge(scored, on=ID).merge(fair, on=ID)

df["decision"] = np.select(
    [df["score"] < dec["score_decline_below"], df["score"] < dec["score_approve_from"]],
    ["Decline", "Refer"], default="Approve")
df["age_band"] = pd.cut(df["AGE_YEARS"], [18, 25, 35, 45, 55, 70],
                        labels=["<25", "25-35", "35-45", "45-55", "55+"]).astype(str)
df["score_band"] = (df["score"] // 10 * 10).astype(int).astype(str) + "s"
df["risk_decile_lgbm"] = pd.qcut(df["pd_lgbm"].rank(method="first", ascending=False), 10,
                                 labels=range(1, 11)).astype(int)
df["outcome"] = np.where(df[Y] == 1, "Defaulted", "Repaid")

keep = [ID, Y, "outcome", "score", "score_band", "pd_scorecard", "pd_lgbm", "risk_decile_lgbm",
        "decision", "CODE_GENDER", "age_band", "AMT_CREDIT", "AMT_INCOME_TOTAL", "NAME_CONTRACT_TYPE",
        "NAME_INCOME_TYPE", "NAME_EDUCATION_TYPE", "EXT_MEAN", "LOAN_TO_VALUE", "YEARS_EMPLOYED"]
df[keep].rename(columns={"CODE_GENDER": "gender"}).to_csv(os.path.join(OUT, "scored_applications.csv"), index=False)

# ---------- 2. gains table (test) ----------
g = df.groupby("risk_decile_lgbm").agg(applicants=(Y, "size"), defaults=(Y, "sum"), avg_pd=("pd_lgbm", "mean"))
g["default_rate"] = g["defaults"] / g["applicants"]
g["cum_share_of_defaults"] = g["defaults"].cumsum() / g["defaults"].sum()
g["lift"] = g["default_rate"] / df[Y].mean()
g.reset_index().to_csv(os.path.join(OUT, "gains_table.csv"), index=False)

# ---------- 3. cut-off trade-off, fairness, strategy, reason codes, scorecard ----------
for f in ["cutoff_analysis", "fairness_report", "decision_strategy", "reason_codes_examples", "scorecard_points"]:
    pd.read_csv(os.path.join(MOD, f + ".csv")).to_csv(os.path.join(OUT, f + ".csv"), index=False)

# ---------- 4. model comparison (long format for a simple bar chart) ----------
m = pd.DataFrame(summary["metrics"]).T.reset_index().rename(columns={"index": "model_set"})
m[["model", "dataset"]] = m["model_set"].str.split(" — ", expand=True)
m.melt(id_vars=["model", "dataset"], value_vars=["AUC", "Gini", "KS"], var_name="metric") \
 .to_csv(os.path.join(OUT, "model_metrics.csv"), index=False)

print("Tableau extracts written to", OUT)
print(sorted(os.listdir(OUT)))
print(g.round(4).to_string())
