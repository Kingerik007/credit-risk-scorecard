-- =====================================================================
-- Bureau (+ bureau balance) → one row per applicant (SK_ID_CURR)
-- Requires view `bb_loan` = output of 01_bureau_balance_features.sql
-- DAYS_* columns are negative = days before the application date
-- =====================================================================
WITH b AS (
    SELECT
        b.*,
        bb.bb_n_months, bb.bb_worst_status, bb.bb_share_months_dpd,
        bb.bb_share_months_dpd30, bb.bb_worst_status_12m, bb.bb_n_dpd_months_12m
    FROM bureau b
    LEFT JOIN bb_loan bb USING (SK_ID_BUREAU)
)
SELECT
    SK_ID_CURR,

    -- ---------- volume ----------
    COUNT(*)                                                         AS bur_n_loans,
    SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN 1 ELSE 0 END)        AS bur_n_active,
    SUM(CASE WHEN CREDIT_ACTIVE = 'Closed' THEN 1 ELSE 0 END)        AS bur_n_closed,
    SUM(CASE WHEN CREDIT_ACTIVE IN ('Bad debt','Sold') THEN 1 ELSE 0 END) AS bur_n_bad_or_sold,
    COUNT(DISTINCT CREDIT_TYPE)                                      AS bur_n_credit_types,
    SUM(CASE WHEN CREDIT_TYPE = 'Credit card' THEN 1 ELSE 0 END)     AS bur_n_credit_cards,
    SUM(CASE WHEN CREDIT_TYPE = 'Microloan'   THEN 1 ELSE 0 END)     AS bur_n_microloans,
    SUM(CASE WHEN CREDIT_TYPE IN ('Mortgage','Car loan') THEN 1 ELSE 0 END) AS bur_n_secured,

    -- ---------- recency / credit age ----------
    -MAX(DAYS_CREDIT) / 30.44                                        AS bur_months_since_last_credit,
    -MIN(DAYS_CREDIT) / 30.44                                        AS bur_months_since_first_credit,
    SUM(CASE WHEN DAYS_CREDIT >= -365 THEN 1 ELSE 0 END)             AS bur_n_loans_last_12m,

    -- ---------- exposure (active loans) ----------
    SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN COALESCE(AMT_CREDIT_SUM, 0)      END) AS bur_active_credit_sum,
    SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN COALESCE(AMT_CREDIT_SUM_DEBT, 0) END) AS bur_active_debt_sum,
    SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN COALESCE(AMT_ANNUITY, 0)         END) AS bur_active_annuity_sum,
    SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN COALESCE(AMT_CREDIT_SUM_DEBT, 0) END)
      / NULLIF(SUM(CASE WHEN CREDIT_ACTIVE = 'Active' THEN AMT_CREDIT_SUM END), 0)   AS bur_active_utilisation,

    -- ---------- delinquency ----------
    SUM(COALESCE(AMT_CREDIT_SUM_OVERDUE, 0))                         AS bur_overdue_amt,
    MAX(CREDIT_DAY_OVERDUE)                                          AS bur_max_days_overdue_now,
    MAX(COALESCE(AMT_CREDIT_MAX_OVERDUE, 0))                         AS bur_max_overdue_amt_ever,
    SUM(COALESCE(CNT_CREDIT_PROLONG, 0))                             AS bur_n_prolongations,

    -- ---------- payment history from bureau_balance ----------
    MAX(bb_worst_status)                                             AS bur_worst_status_ever,
    MAX(bb_worst_status_12m)                                         AS bur_worst_status_12m,
    SUM(bb_n_dpd_months_12m)                                         AS bur_n_dpd_months_12m,
    AVG(bb_share_months_dpd)                                         AS bur_avg_share_months_dpd,
    AVG(bb_share_months_dpd30)                                       AS bur_avg_share_months_dpd30,
    SUM(CASE WHEN bb_n_months IS NOT NULL THEN 1 ELSE 0 END)         AS bur_n_loans_with_history

FROM b
GROUP BY SK_ID_CURR
