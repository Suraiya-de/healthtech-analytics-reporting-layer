-- Dates that cannot be right, and sequences that cannot happen.
-- The window is taken from the data: the first and last month with admissions.

WITH window_bounds AS (
    SELECT
        date_trunc('month', min(admission_date))::date AS window_start,
        (date_trunc('month', max(admission_date)) + interval '1 month' - interval '1 day')::date AS window_end
    FROM clinical.encounters
)
SELECT
    'encounters discharged before they were admitted' AS check_name,
    count(*) AS rows_affected
FROM clinical.encounters, window_bounds
WHERE discharge_date < admission_date
UNION ALL
SELECT
    'encounters with a discharge date but no admission date',
    count(*)
FROM clinical.encounters, window_bounds
WHERE discharge_date IS NOT NULL
  AND admission_date IS NULL
UNION ALL
SELECT
    'admissions dated after the extract window ends',
    count(*)
FROM clinical.encounters, window_bounds
WHERE admission_date > window_end
UNION ALL
SELECT
    'admissions dated in the future',
    count(*)
FROM clinical.encounters, window_bounds
WHERE admission_date > CURRENT_DATE
UNION ALL
SELECT
    'patients born in the future',
    count(*)
FROM clinical.patients, window_bounds
WHERE date_of_birth > CURRENT_DATE
UNION ALL
SELECT
    'patients born after their first admission',
    count(*)
FROM (
    SELECT p.patient_id
    FROM clinical.patients AS p
    JOIN clinical.encounters AS e ON e.patient_id = p.patient_id
    GROUP BY p.patient_id, p.date_of_birth
    HAVING p.date_of_birth > min(e.admission_date)
) AS born_late
UNION ALL
SELECT
    'procedures dated before their encounter was admitted',
    count(*)
FROM clinical.procedures AS pr
JOIN clinical.encounters AS e ON e.encounter_id = pr.encounter_id
WHERE pr.performed_at < e.admission_date
UNION ALL
SELECT
    'procedures dated after their encounter was discharged',
    count(*)
FROM clinical.procedures AS pr
JOIN clinical.encounters AS e ON e.encounter_id = pr.encounter_id
WHERE e.discharge_date IS NOT NULL
  AND pr.performed_at > e.discharge_date
UNION ALL
SELECT
    'bills dated before their encounter was admitted',
    count(*)
FROM clinical.billing AS b
JOIN clinical.encounters AS e ON e.encounter_id = b.encounter_id
WHERE b.billed_at < e.admission_date
UNION ALL
SELECT
    'bills dated after the extract window ends',
    count(*)
FROM clinical.billing AS b, window_bounds
WHERE b.billed_at > window_end
UNION ALL
SELECT
    'stays longer than 365 days',
    count(*)
FROM clinical.encounters
WHERE discharge_date - admission_date > 365
UNION ALL
SELECT
    'dispositions recorded with no discharge date',
    count(*)
FROM clinical.encounters
WHERE discharge_disposition IS NOT NULL
  AND discharge_date IS NULL
UNION ALL
SELECT
    'stays of zero days (admitted and discharged the same day)',
    count(*)
FROM clinical.encounters
WHERE discharge_date = admission_date;

SELECT
    (SELECT min(admission_date) FROM clinical.encounters) AS first_admission,
    (SELECT max(admission_date) FROM clinical.encounters) AS last_admission,
    (SELECT min(discharge_date) FROM clinical.encounters) AS first_discharge,
    (SELECT max(discharge_date) FROM clinical.encounters) AS last_discharge,
    (SELECT min(billed_at) FROM clinical.billing) AS first_bill,
    (SELECT max(billed_at) FROM clinical.billing) AS last_bill,
    (SELECT min(date_of_birth) FROM clinical.patients) AS earliest_birth,
    (SELECT max(date_of_birth) FROM clinical.patients) AS latest_birth;
