-- Money that does not add up.

SELECT
    'negative charge amounts' AS check_name,
    count(*) AS rows_affected,
    coalesce(sum(charge_amount), 0) AS amount
FROM clinical.billing
WHERE charge_amount < 0
UNION ALL
SELECT
    'paid more than charged',
    count(*),
    coalesce(sum(paid_amount - charge_amount), 0)
FROM clinical.billing
WHERE paid_amount > charge_amount
UNION ALL
SELECT
    'negative paid amounts',
    count(*),
    coalesce(sum(paid_amount), 0)
FROM clinical.billing
WHERE paid_amount < 0
UNION ALL
SELECT
    'charge missing or zero',
    count(*),
    0::numeric
FROM clinical.billing
WHERE coalesce(charge_amount, 0) = 0
UNION ALL
SELECT
    'paid missing or zero',
    count(*),
    0::numeric
FROM clinical.billing
WHERE coalesce(paid_amount, 0) = 0
UNION ALL
SELECT
    'encounters with no billing row',
    count(*),
    0::numeric
FROM clinical.encounters AS e
WHERE NOT EXISTS (
    SELECT 1 FROM clinical.billing AS b WHERE b.encounter_id = e.encounter_id
)
ORDER BY rows_affected DESC;

SELECT
    count(*) AS billing_rows,
    min(charge_amount) AS min_charge,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY charge_amount) AS median_charge,
    percentile_cont(0.99) WITHIN GROUP (ORDER BY charge_amount) AS p99_charge,
    max(charge_amount) AS max_charge,
    min(paid_amount) AS min_paid,
    max(paid_amount) AS max_paid
FROM clinical.billing;

SELECT
    payment_status,
    count(*) AS rows,
    count(*) FILTER (WHERE coalesce(paid_amount, 0) = 0) AS rows_with_zero_paid,
    count(*) FILTER (WHERE paid_amount > charge_amount) AS rows_paid_over_charge,
    coalesce(sum(charge_amount), 0) AS total_charge,
    coalesce(sum(paid_amount), 0) AS total_paid
FROM clinical.billing
GROUP BY payment_status
ORDER BY rows DESC;
