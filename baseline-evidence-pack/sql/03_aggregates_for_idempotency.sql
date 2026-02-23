-- Idempotency aggregates for baseline evidence
-- Designed to be run twice; results should be identical.
-- Assumptions to update:
--   1) Orders table: CURATED.ORDERS with order_date, subtotal, tax, shipping, discount, fulfilled_ratio,
--      source_file_id or ingest_batch_id.
--   2) POS table: CURATED.POS with transaction_date, total_amount, source_file_id or ingest_batch_id.
--   3) Returns table: CURATED.RETURNS with return_date, return_amount, source_file_id or ingest_batch_id.
--   4) Settlements table: CURATED.SETTLEMENTS with settlement_date, amount, source_file_id or ingest_batch_id.

WITH orders_base AS (
    SELECT
        CAST(order_date AS DATE) AS date,
        subtotal,
        tax,
        shipping,
        discount,
        fulfilled_ratio,
        source_file_id,
        ingest_batch_id
    FROM CURATED.ORDERS
    WHERE CAST(order_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
pos_base AS (
    SELECT
        CAST(transaction_date AS DATE) AS date,
        total_amount,
        source_file_id,
        ingest_batch_id
    FROM CURATED.POS
    WHERE CAST(transaction_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
returns_base AS (
    SELECT
        CAST(return_date AS DATE) AS date,
        return_amount,
        source_file_id,
        ingest_batch_id
    FROM CURATED.RETURNS
    WHERE CAST(return_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
settlements_base AS (
    SELECT
        CAST(settlement_date AS DATE) AS date,
        amount,
        source_file_id,
        ingest_batch_id
    FROM CURATED.SETTLEMENTS
    WHERE CAST(settlement_date AS DATE) BETWEEN '2026-01-22' AND '2026-02-13'
),
orders_recognized AS (
    SELECT
        date,
        SUM((subtotal + tax + shipping - discount) * COALESCE(fulfilled_ratio, 0)) AS orders_recognized_revenue
    FROM orders_base
    GROUP BY date
),
pos_revenue AS (
    SELECT
        date,
        SUM(total_amount) AS pos_gross_revenue
    FROM pos_base
    GROUP BY date
),
returns_agg AS (
    SELECT
        date,
        SUM(return_amount) AS returns_amount
    FROM returns_base
    GROUP BY date
),
net_revenue AS (
    SELECT
        COALESCE(o.date, p.date) AS date,
        COALESCE(o.orders_recognized_revenue, 0)
            + COALESCE(p.pos_gross_revenue, 0)
            - COALESCE(r.returns_amount, 0) AS net_revenue
    FROM orders_recognized o
    FULL OUTER JOIN pos_revenue p
        ON o.date = p.date
    LEFT JOIN returns_agg r
        ON COALESCE(o.date, p.date) = r.date
),
settlements_agg AS (
    SELECT
        date,
        SUM(amount) AS settlements_amount
    FROM settlements_base
    GROUP BY date
)
SELECT
    'table_row_counts' AS metric_group,
    'orders' AS metric_name,
    COUNT(*) AS row_count,
    COUNT(DISTINCT source_file_id) AS distinct_source_file_id,
    COUNT(DISTINCT ingest_batch_id) AS distinct_ingest_batch_id,
    NULL AS metric_value
FROM orders_base
UNION ALL
SELECT
    'table_row_counts' AS metric_group,
    'pos' AS metric_name,
    COUNT(*) AS row_count,
    COUNT(DISTINCT source_file_id) AS distinct_source_file_id,
    COUNT(DISTINCT ingest_batch_id) AS distinct_ingest_batch_id,
    NULL AS metric_value
FROM pos_base
UNION ALL
SELECT
    'table_row_counts' AS metric_group,
    'returns' AS metric_name,
    COUNT(*) AS row_count,
    COUNT(DISTINCT source_file_id) AS distinct_source_file_id,
    COUNT(DISTINCT ingest_batch_id) AS distinct_ingest_batch_id,
    NULL AS metric_value
FROM returns_base
UNION ALL
SELECT
    'table_row_counts' AS metric_group,
    'settlements' AS metric_name,
    COUNT(*) AS row_count,
    COUNT(DISTINCT source_file_id) AS distinct_source_file_id,
    COUNT(DISTINCT ingest_batch_id) AS distinct_ingest_batch_id,
    NULL AS metric_value
FROM settlements_base
UNION ALL
SELECT
    'aggregate_totals' AS metric_group,
    'sum_net_revenue' AS metric_name,
    NULL AS row_count,
    NULL AS distinct_source_file_id,
    NULL AS distinct_ingest_batch_id,
    SUM(net_revenue) AS metric_value
FROM net_revenue
UNION ALL
SELECT
    'aggregate_totals' AS metric_group,
    'sum_orders_recognized_revenue' AS metric_name,
    NULL AS row_count,
    NULL AS distinct_source_file_id,
    NULL AS distinct_ingest_batch_id,
    SUM(orders_recognized_revenue) AS metric_value
FROM orders_recognized
UNION ALL
SELECT
    'aggregate_totals' AS metric_group,
    'sum_settlements_amount' AS metric_name,
    NULL AS row_count,
    NULL AS distinct_source_file_id,
    NULL AS distinct_ingest_batch_id,
    SUM(settlements_amount) AS metric_value
FROM settlements_agg
ORDER BY metric_group, metric_name;
