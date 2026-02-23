-- Settlement corrections check (is_correction = true)
-- Demonstrates original rows, correction rows, and net effect on totals.
-- Assumptions to update:
--   1) Settlements table: CURATED.SETTLEMENTS with settlement_id, original_settlement_id,
--      settlement_date, amount, is_correction.

WITH settlements_base AS (
    SELECT
        settlement_id,
        original_settlement_id,
        CAST(settlement_date AS DATE) AS settlement_date,
        amount,
        is_correction
    FROM CURATED.SETTLEMENTS
    WHERE CAST(settlement_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
detail_rows AS (
    SELECT
        'ORIGINAL' AS row_type,
        settlement_id,
        original_settlement_id,
        settlement_date,
        amount
    FROM settlements_base
    WHERE is_correction = FALSE
    UNION ALL
    SELECT
        'CORRECTION' AS row_type,
        settlement_id,
        original_settlement_id,
        settlement_date,
        amount
    FROM settlements_base
    WHERE is_correction = TRUE
),
net_effect AS (
    SELECT
        COALESCE(original_settlement_id, settlement_id) AS settlement_group_id,
        SUM(CASE WHEN is_correction = FALSE THEN amount ELSE 0 END) AS original_amount,
        SUM(CASE WHEN is_correction = TRUE THEN amount ELSE 0 END) AS correction_amount,
        SUM(amount) AS net_amount
    FROM settlements_base
    GROUP BY COALESCE(original_settlement_id, settlement_id)
)
SELECT
    row_type,
    settlement_id,
    original_settlement_id,
    settlement_date,
    amount
FROM detail_rows
ORDER BY settlement_date, row_type, settlement_id;

-- Net effect of corrections on revenue totals.
SELECT
    settlement_group_id,
    original_amount,
    correction_amount,
    net_amount
FROM net_effect
ORDER BY settlement_group_id;
