-- Where the data covers time, and where it stops covering it.

SELECT
    date_trunc('month', admission_date)::date AS month,
    count(*) AS encounters,
    count(*) FILTER (WHERE department_id IS NULL) AS without_department,
    count(DISTINCT specialty_id) AS specialties,
    count(DISTINCT patient_id) AS patients
FROM clinical.encounters
GROUP BY
    date_trunc('month', admission_date)::date
ORDER BY
    month;

SELECT
    extract(year FROM admission_date)::integer AS year,
    count(*) AS encounters,
    count(*) FILTER (WHERE department_id IS NULL) AS without_department,
    round(100.0 * count(*) FILTER (WHERE department_id IS NULL) / count(*), 1) AS pct_without_department
FROM clinical.encounters
GROUP BY
    extract(year FROM admission_date)::integer
ORDER BY
    year;

SELECT
    s.specialty_name,
    count(DISTINCT date_trunc('month', e.admission_date)) AS months_present,
    count(e.encounter_id) AS encounters
FROM clinical.specialties AS s
LEFT JOIN clinical.encounters AS e ON e.specialty_id = s.specialty_id
GROUP BY
    s.specialty_name
ORDER BY
    months_present,
    encounters DESC;
