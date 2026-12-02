-- Network-wide figures quoted in the client memo, read from the live layer.
-- Saved output: results/layer/factor_<N>/memo_figures.out
\set ON_ERROR_STOP on

SELECT
    count(*) FILTER (WHERE is_readmission_30d IS NOT NULL) AS eligible_discharges,
    count(*) FILTER (WHERE is_readmission_30d) AS readmissions_30d,
    round(
        100.0 * count(*) FILTER (WHERE is_readmission_30d)
        / count(*) FILTER (WHERE is_readmission_30d IS NOT NULL),
        1
    ) AS readmission_rate_pct,
    count(*) FILTER (WHERE is_return_30d_literal IS NOT NULL) AS closed_discharges,
    count(*) FILTER (WHERE is_return_30d_literal) AS literal_returns_30d,
    round(
        100.0 * count(*) FILTER (WHERE is_return_30d_literal)
        / count(*) FILTER (WHERE is_return_30d_literal IS NOT NULL),
        1
    ) AS literal_rate_pct
FROM reporting.fact_encounter;

SELECT
    count(*) AS billed_encounters,
    sum(charge_amount) AS charged,
    sum(paid_amount) AS collected,
    round(100.0 * sum(paid_amount) / sum(charge_amount), 1) AS collected_pct,
    count(*) FILTER (WHERE payment_status = 'paid') AS marked_paid,
    count(*) FILTER (WHERE payment_status = 'paid' AND paid_amount = 0) AS marked_paid_nothing_paid
FROM reporting.fact_billing;

SELECT
    payment_status,
    round(100.0 * sum(paid_amount) / sum(charge_amount), 1) AS collected_pct
FROM reporting.fact_billing
GROUP BY
    payment_status
ORDER BY
    payment_status;
