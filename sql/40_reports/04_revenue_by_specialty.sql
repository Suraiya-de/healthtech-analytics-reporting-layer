-- Q4: revenue by specialty by month, from the summary built at refresh.
-- Charge, paid, written-off and outstanding are separate measures; paid is the
-- headline collected figure.
SELECT
    s.specialty_name,
    d.full_date AS month_start,
    r.billed_encounters,
    r.charge_amount,
    r.paid_amount,
    r.written_off_amount,
    r.outstanding_amount
FROM reporting.agg_specialty_month_revenue AS r
JOIN reporting.dim_specialty AS s ON s.specialty_key = r.specialty_key
JOIN reporting.dim_date AS d ON d.date_key = r.month_key
WHERE r.specialty_key <> -1
ORDER BY
    d.full_date,
    s.specialty_name;
