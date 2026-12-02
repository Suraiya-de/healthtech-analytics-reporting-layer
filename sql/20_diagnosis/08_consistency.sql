-- Where the recorded specialty disagrees with the provider's own specialty,
-- and what the 30-day readmission definition cannot see.

SELECT
    count(*) AS encounters_with_provider,
    count(*) FILTER (WHERE e.specialty_id <> p.specialty_id) AS disagreeing,
    round(100.0 * count(*) FILTER (WHERE e.specialty_id <> p.specialty_id) / count(*), 1) AS pct_disagreeing
FROM clinical.encounters AS e
JOIN clinical.providers AS p ON p.provider_id = e.provider_id;

SELECT
    e.specialty_id AS encounter_specialty_id,
    p.specialty_id AS provider_specialty_id,
    count(*) AS encounters
FROM clinical.encounters AS e
JOIN clinical.providers AS p ON p.provider_id = e.provider_id
WHERE e.specialty_id <> p.specialty_id
GROUP BY
    e.specialty_id,
    p.specialty_id
ORDER BY
    encounters DESC
LIMIT 15;

WITH discharges AS (
    SELECT
        encounter_id,
        patient_id,
        discharge_date,
        discharge_disposition,
        visit_type
    FROM clinical.encounters
    WHERE discharge_date IS NOT NULL
),
return_visits AS (
    SELECT
        d.encounter_id AS index_encounter_id,
        d.discharge_disposition,
        later.visit_type AS return_visit_type,
        later.admission_date - d.discharge_date AS days_between
    FROM discharges AS d
    JOIN clinical.encounters AS later
        ON later.patient_id = d.patient_id
       AND later.encounter_id <> d.encounter_id
       AND later.admission_date > d.discharge_date
)
SELECT 'discharged encounters' AS measure, count(*)::text AS value FROM discharges
UNION ALL
SELECT 'encounters still open (no discharge date)', count(*)::text
FROM clinical.encounters
WHERE discharge_date IS NULL
UNION ALL
SELECT '30-day returns', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 30
UNION ALL
SELECT '30-day returns whose index discharge was flagged planned_readmission', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 30
  AND discharge_disposition = 'planned_readmission'
UNION ALL
SELECT 'returns within 7 days', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 7
UNION ALL
SELECT 'returns within 14 days', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 14
UNION ALL
SELECT 'returns within 60 days', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 60
UNION ALL
SELECT 'returns within 90 days', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 90
UNION ALL
SELECT 'returns that arrive as inpatients', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 30
  AND return_visit_type = 'inpatient'
UNION ALL
SELECT 'returns that arrive as outpatients', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 30
  AND return_visit_type = 'outpatient'
UNION ALL
SELECT 'returns that arrive as emergency', count(DISTINCT index_encounter_id)::text
FROM return_visits
WHERE days_between <= 30
  AND return_visit_type = 'emergency';

SELECT
    count(*) AS visits_starting_on_a_discharge_day,
    count(DISTINCT d.encounter_id) AS discharges_involved
FROM clinical.encounters AS d
JOIN clinical.encounters AS later
    ON later.patient_id = d.patient_id
   AND later.encounter_id <> d.encounter_id
   AND later.admission_date = d.discharge_date
WHERE d.discharge_date IS NOT NULL;
