-- Baseline revenue for 2026-01-22 through 2026-02-13
-- Assumptions to update:
--   1) Orders table: CURATED.ORDERS (Web/Mobile) with order_date, channel, subtotal, tax,
--      shipping, discount, fulfilled_ratio.
--   2) POS table: CURATED.POS (POS) with transaction_date, total_amount.
--   3) Returns table: CURATED.RETURNS with return_date, return_amount, channel OR join keys
--      to orders/pos to derive channel.
--   4) Channels expected: Web, Mobile, POS.

WITH orders_base AS (
    SELECT
        CAST(order_date AS DATE) AS date,
        channel,
        subtotal,
        tax,
        shipping,
        discount,
        fulfilled_ratio
    FROM CURATED.ORDERS
    WHERE CAST(order_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
orders_revenue AS (
    -- Recognized revenue for Web/Mobile using fulfilled_ratio.
    SELECT
        date,
        channel,
        SUM((subtotal + tax + shipping - discount) * COALESCE(fulfilled_ratio, 0)) AS gross_revenue
    FROM orders_base
    GROUP BY date, channel
),
pos_base AS (
    SELECT
        CAST(transaction_date AS DATE) AS date,
        'POS' AS channel,
        total_amount
    FROM CURATED.POS
    WHERE CAST(transaction_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
pos_revenue AS (
    -- POS revenue uses POS totals (no fulfilled_ratio unless it exists in your schema).
    SELECT
        date,
        channel,
        SUM(total_amount) AS gross_revenue
    FROM pos_base
    GROUP BY date, channel
),
gross_revenue AS (
    SELECT date, channel, gross_revenue FROM orders_revenue
    UNION ALL
    SELECT date, channel, gross_revenue FROM pos_revenue
),
returns_base AS (
    SELECT
        CAST(return_date AS DATE) AS date,
        -- If channel is not present, replace with a join to orders/pos.
        channel,
        return_amount
    FROM CURATED.RETURNS
    WHERE CAST(return_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
returns_agg AS (
    SELECT
        date,
        channel,
        SUM(return_amount) AS returns_amount
    FROM returns_base
    GROUP BY date, channel
)
SELECT
    g.date AS date,
    g.channel AS channel,
    g.gross_revenue AS gross_revenue,
    COALESCE(r.returns_amount, 0) AS returns_amount,
    g.gross_revenue - COALESCE(r.returns_amount, 0) AS net_revenue
FROM gross_revenue g
LEFT JOIN returns_agg r
    ON g.date = r.date
    AND g.channel = r.channel
ORDER BY g.date, g.channel;
