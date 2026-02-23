-- Reconciliation of Orders recognized revenue vs Settlements (daily)
-- Orders recognized revenue formula:
--   (Subtotal + Tax + Shipping - Discount) * Fulfilled_Ratio
-- Assumptions to update:
--   1) Orders table: CURATED.ORDERS with order_date, subtotal, tax, shipping, discount, fulfilled_ratio.
--   2) Settlements table: CURATED.SETTLEMENTS with settlement_date, amount, is_correction.

WITH orders_base AS (
    SELECT
        CAST(order_date AS DATE) AS period,
        subtotal,
        tax,
        shipping,
        discount,
        fulfilled_ratio
    FROM CURATED.ORDERS
    WHERE CAST(order_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
orders_recognized AS (
    SELECT
        period,
        SUM((subtotal + tax + shipping - discount) * COALESCE(fulfilled_ratio, 0)) AS orders_recognized_revenue
    FROM orders_base
    GROUP BY period
),
settlements_base AS (
    SELECT
        CAST(settlement_date AS DATE) AS period,
        amount
    FROM CURATED.SETTLEMENTS
    WHERE CAST(settlement_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
settlements_agg AS (
    SELECT
        period,
        SUM(amount) AS settlements_amount
    FROM settlements_base
    GROUP BY period
),
recon AS (
    SELECT
        COALESCE(o.period, s.period) AS period,
        o.orders_recognized_revenue,
        s.settlements_amount,
        COALESCE(o.orders_recognized_revenue, 0) - COALESCE(s.settlements_amount, 0) AS variance
    FROM orders_recognized o
    FULL OUTER JOIN settlements_agg s
        ON o.period = s.period
)
SELECT
    period,
    orders_recognized_revenue,
    settlements_amount,
    variance,
    -- Common variance causes: unsettled orders, timing differences, chargebacks, or corrections.
    CASE
        WHEN orders_recognized_revenue IS NULL THEN 'No orders recognized for period'
        WHEN settlements_amount IS NULL THEN 'No settlements for period'
        WHEN ABS(variance) > 0.01 THEN 'Investigate variance (timing, unsettled orders, corrections)'
        ELSE NULL
    END AS exception_reason
FROM recon
ORDER BY period;
