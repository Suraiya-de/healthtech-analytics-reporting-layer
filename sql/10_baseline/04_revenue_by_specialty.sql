-- Q4: revenue by specialty by month, from billing.
-- Charge, paid and unpaid are separate measures. Paid is the headline
-- collected measure; the other two are kept so the gap is visible.
SELECT
    s.specialty_name,
    date_trunc('month', b.billed_at)::date AS month_start,
    count(DISTINCT b.encounter_id) AS billed_encounters,
    sum(b.charge_amount) AS charge_amount,
    sum(b.paid_amount) AS paid_amount,
    sum(b.charge_amount - b.paid_amount) AS unpaid_amount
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
