-- Q3: 30-day readmission rate by specialty.
-- A readmission is a later encounter for the same patient admitted within 30
-- days of the index discharge. Only discharged encounters can be readmitted;
-- the specialty credited is the one that discharged the patient.
--
-- Like-for-like with the layer's literal flag (is_return_30d_literal in
-- sql/30_layer/02_load.sql): both take a later admission strictly after the
-- discharge day and at most 30 days after it, of any visit type, never the
-- encounter itself. The one difference is the denominator: this query keeps
-- discharges whose patient_id has no row in clinical.patients, which the layer
-- maps to key -1 and leaves out. At 4x the per-specialty return counts are
-- identical and the discharge counts differ by those rows only
-- (results/scaled/factor_4 and results/layer/factor_4, file 03).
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
