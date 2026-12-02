-- Two encounters for the same patient that overlap in time.
-- Dates only, so a same-day pair counts as an overlap. The real signal is a
-- later stay starting strictly inside an earlier one.

WITH stays AS (
    SELECT
        encounter_id,
        patient_id,
        admission_date,
        discharge_date,
        visit_type,
        specialty_id
    FROM clinical.encounters
    WHERE discharge_date IS NOT NULL
)
SELECT
    count(*) AS overlapping_pairs,
    count(DISTINCT a.patient_id) AS patients_involved,
    count(*) FILTER (WHERE a.visit_type = 'inpatient' AND b.visit_type = 'inpatient') AS both_inpatient,
    count(*) FILTER (WHERE a.specialty_id <> b.specialty_id) AS different_specialty
FROM stays AS a
JOIN stays AS b
    ON b.patient_id = a.patient_id
   AND b.encounter_id > a.encounter_id
   AND b.admission_date < a.discharge_date
   AND b.admission_date > a.admission_date;

SELECT
    a.patient_id,
    a.encounter_id AS earlier_encounter,
    a.visit_type AS earlier_type,
    a.admission_date AS earlier_admission,
    a.discharge_date AS earlier_discharge,
    b.encounter_id AS later_encounter,
    b.visit_type AS later_type,
    b.admission_date AS later_admission,
    b.discharge_date AS later_discharge
FROM clinical.encounters AS a
JOIN clinical.encounters AS b
    ON b.patient_id = a.patient_id
   AND b.encounter_id > a.encounter_id
   AND b.admission_date < a.discharge_date
   AND b.admission_date > a.admission_date
WHERE a.discharge_date IS NOT NULL
  AND b.discharge_date IS NOT NULL
ORDER BY
    a.patient_id
LIMIT 5;
