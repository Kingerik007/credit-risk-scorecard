-- =====================================================================
-- Bureau balance → one row per previous credit (SK_ID_BUREAU)
-- STATUS codes: C = closed, X = unknown, 0 = no DPD,
--               1 = 1-30 DPD, 2 = 31-60, 3 = 61-90, 4 = 91-120, 5 = 120+ DPD / written off
-- MONTHS_BALANCE: 0 = month of application, -1 = one month before, ...
-- =====================================================================
WITH bb AS (
    SELECT
        SK_ID_BUREAU,
        MONTHS_BALANCE,
        STATUS,
        CASE WHEN STATUS IN ('1','2','3','4','5') THEN CAST(STATUS AS INTEGER) ELSE 0 END AS dpd_bucket
    FROM bureau_balance
)
SELECT
    SK_ID_BUREAU,
    COUNT(*)                                                    AS bb_n_months,
    MAX(dpd_bucket)                                             AS bb_worst_status,
    AVG(CASE WHEN dpd_bucket >= 1 THEN 1.0 ELSE 0.0 END)        AS bb_share_months_dpd,
    AVG(CASE WHEN dpd_bucket >= 2 THEN 1.0 ELSE 0.0 END)        AS bb_share_months_dpd30,
    -- recent behaviour: last 12 months only
    MAX(CASE WHEN MONTHS_BALANCE >= -12 THEN dpd_bucket END)    AS bb_worst_status_12m,
    SUM(CASE WHEN MONTHS_BALANCE >= -12 AND dpd_bucket >= 1
             THEN 1 ELSE 0 END)                                 AS bb_n_dpd_months_12m,
    AVG(CASE WHEN STATUS = 'X' THEN 1.0 ELSE 0.0 END)           AS bb_share_unknown
FROM bb
GROUP BY SK_ID_BUREAU
