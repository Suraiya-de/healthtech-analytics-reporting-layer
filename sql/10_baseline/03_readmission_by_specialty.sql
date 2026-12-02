-- Q3: 30-day readmission rate by specialty.
-- A readmission is a later encounter for the same patient admitted within 30
-- days of the index discharge. Only discharged encounters can be readmitted;
-- the specialty credited is the one that discharged the patient.
WITH discharges AS (
    SELECT
        e.encounter_id,
        e.patient_id,
        e.specialty_id,
        e.discharge_date
    FROM clinical.encounters AS e
    WHERE e.discharge_date IS NOT NULL
),
readmissions AS (
    SELECT
        d.encounter_id AS index_encounter_id
    FROM discharges AS d
    WHERE EXISTS (
        SELECT 1
        FROM clinical.encounters AS later
        WHERE later.patient_id = d.patient_id
          AND later.encounter_id <> d.encounter_id
          AND later.admission_date > d.discharge_date
          AND later.admission_date <= d.discharge_date + 30
    )
)
SELECT
    s.specialty_name,
    count(*) AS discharges,
    count(r.index_encounter_id) AS readmissions_30d,
    round(100.0 * count(r.index_encounter_id) / count(*), 1) AS readmission_rate_pct
FROM discharges AS d
JOIN clinical.specialties AS s
    ON s.specialty_id = d.specialty_id
LEFT JOIN readmissions AS r
    ON r.index_encounter_id = d.encounter_id
GROUP BY
    s.specialty_name
ORDER BY
    readmission_rate_pct DESC,
    s.specialty_name;
