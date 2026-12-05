# Model Risk Memo — Retail Credit Application Scorecard (PD Model)

**Prepared by:** Rajat Rohilla · **Date:** December 2026 · **Status:** Portfolio project — development & self-validation  
**Format:** follows the structure of US supervisory guidance on model risk management (SR 11-7): purpose, data, methodology, performance, limitations, governance & monitoring.

---

## 1. Purpose and intended use
Estimate the **probability of default (PD)** of a new consumer-loan applicant at the point of application, in order to:
1. make **approve / refer / decline** decisions,
2. give every declined applicant **principal reasons** (adverse-action reason codes), and
3. feed expected-loss estimates (PD × LGD × EAD) for pricing and provisioning discussions.

**Out of scope:** behavioural scoring of existing customers, collections, regulatory capital (IRB) PD calibration.

**Definition of default:** `TARGET = 1` — the client had payment difficulties on at least one of the first instalments of the loan (as defined by the data provider).

## 2. Data
| Item | Detail |
|---|---|
| Source | Home Credit Default Risk (public Kaggle dataset): applications, credit-bureau records, monthly bureau payment status |
| Population | 307,511 applications, 8.07% default rate |
| Bureau data | 1.72M prior credits; 27.3M monthly status records, aggregated in SQL to 25 applicant-level features |
| Split | Stratified random 60 / 20 / 20 → train 184,506 · validation 61,502 · test 61,503 |
| Key data-quality treatments | `DAYS_EMPLOYED = 365243` placeholder (18% of rows, almost all pensioners) set to missing + flag; 47 housing fields (mostly > 50% missing) dropped; amounts winsorised at train 1st / 99th percentiles; missing values kept as information (own WoE bin / native handling in LightGBM) |
| Protected attributes | `CODE_GENDER` excluded from all model inputs; kept separately for fairness testing |

**Data limitation:** the split is random, not out-of-time. Application dates are not available, so performance on future vintages is not directly evidenced (see §6).

## 3. Methodology
**Champion — WoE logistic-regression scorecard (13 features).**  
Numeric variables binned from deciles and merged until Weight of Evidence is monotonic, each bin ≥ 5% of applicants, missing as a separate bin; categoricals with < 1% share grouped. Variables screened by Information Value (≥ 0.02), de-correlated (|ρ| ≤ 0.6 on WoE), then chosen by forward selection on validation Gini with the constraint that **every coefficient has the expected sign**. Scaled to points: **600 = odds 50:1, PDO = 20**.

Final scorecard variables: average external bureau score, external score 3, down-payment share, occupation, education, years employed, active-credit utilisation, maximum overdue amount ever, number of active bureau loans, months since first bureau credit, car age, total housing area, days since phone change.

**Challenger — LightGBM (97 features).** Regularised gradient boosting (learning rate 0.03, 31 leaves, ≥ 200 rows per leaf, L2 = 10, feature/row subsampling), early stopping on validation AUC (804 rounds). Explained with SHAP.

## 4. Performance
| Model | Valid AUC | Valid Gini | **Test Gini** | Test KS |
|---|---|---|---|---|
| Scorecard (champion) | 0.740 | 0.480 | **0.494** | 0.365 |
| LightGBM (challenger) | 0.775 | 0.550 | **0.553** | 0.415 |

- **Rank-ordering:** default rate falls monotonically across all 10 risk deciles. The riskiest decile (LightGBM, test) defaults at **28.6%** (3.5× average) and holds **35%** of all defaults; the riskiest 30% hold **67%**.
- **Calibration:** predicted PD tracks observed default rate across 20 bins for both models — PDs can be used directly for expected loss.
- **Stability:** test ≈ validation for both models; PSI validation → test 0.0005 (score) and 0.0003 (PD).
- **Over-fitting check:** LightGBM train AUC 0.86 vs validation 0.77; the gap does not translate into test degradation thanks to early stopping, but it is monitored.

## 5. Decision strategy (business use)
Assumptions: LGD 45% (Basel F-IRB senior unsecured), EAD = loan amount, lifetime margin on a good loan 15%.

| Band | Scorecard score | Share of applicants | Default rate (test) |
|---|---|---|---|
| Approve | ≥ 537 | 85.8% | 5.6% |
| Refer to underwriter | 521 – 536 | 9.4% | 18.7% |
| Decline | < 521 | 4.8% | 30.9% |

At the profit-optimal cut-off (95% approval, PD ≤ 0.26) the model rejects **22% of eventual defaulters while turning away 3.4% of good customers**, lowering the approved-book default rate from 8.1% to 6.6%. **Sensitivity:** with a 5% margin the optimum falls to 75% approval; with 20% it rises to 97.5%. The cut-off must be set with Finance using actual margins.

## 6. Limitations and model risks
| # | Risk | Severity | Mitigation |
|---|---|---|---|
| 1 | **Concentration on external bureau scores** — `EXT_MEAN` alone has IV 0.61 and is the top SHAP driver | High | Re-validate if the bureau changes its score; monitor the score's own PSI monthly |
| 2 | **No out-of-time validation** — random split only | Medium | Before production, back-test on the most recent vintages; track early-delinquency (e.g. 3-month) as a leading indicator |
| 3 | **Fair-lending proxies** — education, occupation and employer sector are inputs and appear in reason codes | Medium | Document business necessity; test less-discriminatory alternatives; legal/compliance review |
| 4 | **Under-25 approval parity** — adverse impact ratio 0.80, at the four-fifths threshold | Medium | Monthly AIR monitoring; approved under-25s default at the same rate as 25–35s, so the gap tracks risk, but keep under review |
| 5 | **Reject inference not performed** — only booked loans have outcomes | Medium | Standard limitation of application scorecards; consider reject inference / small test-and-learn approvals in the refer band |
| 6 | **Profit assumptions are illustrative** (margin, LGD) | Medium | Replace with Finance figures; cut-off shown as a range |
| 7 | **LightGBM governance** — less transparent, 97 inputs | Low–Med | Used as challenger; SHAP reason codes documented if promoted |

## 7. Fairness testing (validation set; "approved" = approve or refer)
| Group | Approval rate | Adverse impact ratio | Default rate if approved | AUC |
|---|---|---|---|---|
| Female | 96.2% | 1.00 | 6.1% | 0.772 |
| Male | 93.0% | **0.97** | 8.6% | 0.769 |
| Age < 25 | 79.4% | **0.80** ⚠ | 9.0% | 0.743 |
| Age 25–35 | 91.8% | 0.93 | 9.0% | 0.769 |
| Age 55+ | 99.1% | 1.00 | 5.2% | 0.742 |

No adverse impact by gender. Under-25s are at the threshold and flagged for monitoring (see §6 risk 4).

## 8. Ongoing monitoring
| Metric | Frequency | Green | Amber | Red → re-develop |
|---|---|---|---|---|
| Score PSI vs development sample | Monthly | < 0.10 | 0.10 – 0.25 | > 0.25 |
| Characteristic PSI (top 10 inputs, incl. `EXT_MEAN`) | Monthly | < 0.10 | 0.10 – 0.25 | > 0.25 |
| Gini on matured accounts (scorecard) | Quarterly | > 0.45 | 0.40 – 0.45 | < 0.40 |
| Actual vs predicted default rate by score band | Quarterly | within ±20% | ±20–40% | > ±40% |
| Approval-rate AIR by gender and age | Monthly | ≥ 0.85 | 0.80 – 0.85 | < 0.80 |
| Override rate in refer band | Monthly | tracked | — | — |

## 9. Recommendation
Adopt the **13-variable scorecard as champion** for application decisions and reason codes — it is transparent, well calibrated, stable and within 6 Gini points of the challenger. Run **LightGBM as challenger** for risk-based pricing analysis and periodic benchmarking; consider promotion once out-of-time validation and governance review of SHAP-based reason codes are complete.
