-- Q1: encounters and distinct patients by visit type, per specialty, per month.
-- Reads the summary built at refresh, so the cost does not grow with the fact.
SELECT
    s.specialty_name,
    d.full_date AS month_start,
    a.visit_type,
    a.encounters,
    a.patients
FROM reporting.agg_specialty_month AS a
JOIN reporting.dim_specialty AS s ON s.specialty_key = a.specialty_key
JOIN reporting.dim_date AS d ON d.date_key = a.month_key
WHERE a.specialty_key <> -1
ORDER BY
    d.full_date,
    s.specialty_name,
    a.visit_type;
