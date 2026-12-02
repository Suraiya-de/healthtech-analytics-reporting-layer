-- Q1: encounter volume and distinct patients by visit type, per specialty, per month.
-- Reporting month is the admission month. Row grain is specialty x month x visit type.
SELECT
    s.specialty_name,
    date_trunc('month', e.admission_date)::date AS month_start,
    e.visit_type,
    count(*) AS encounters,
    count(DISTINCT e.patient_id) AS patients
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
WHERE e.admission_date IS NOT NULL
GROUP BY
    s.specialty_name,
    date_trunc('month', e.admission_date)::date,
    e.visit_type
ORDER BY
    month_start,
    s.specialty_name,
    e.visit_type;
