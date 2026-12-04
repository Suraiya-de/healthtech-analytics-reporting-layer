-- Q4: revenue by specialty by month, from billing.
-- Charge and paid are separate measures; paid is the headline collected
-- measure. The source has no written-off or outstanding column, so the gap is
-- one figure here. It is named after the two layer columns it equals
-- (written_off_amount + outstanding_amount in sql/40_reports/04), which the
-- layer splits by payment_status at refresh.
SELECT
    s.specialty_name,
    date_trunc('month', b.billed_at)::date AS month_start,
    count(DISTINCT b.encounter_id) AS billed_encounters,
    sum(b.charge_amount) AS charge_amount,
    sum(b.paid_amount) AS paid_amount,
    sum(b.charge_amount - b.paid_amount) AS written_off_plus_outstanding_amount
FROM clinical.billing AS b
JOIN clinical.encounters AS e
    ON e.encounter_id = b.encounter_id
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
WHERE b.billed_at IS NOT NULL
GROUP BY
    s.specialty_name,
    date_trunc('month', b.billed_at)::date
ORDER BY
    month_start,
    s.specialty_name;
