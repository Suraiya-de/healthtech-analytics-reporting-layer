-- Every distinct value in every category column reports depend on, then a
-- casing and whitespace check on every free-text column a report groups or
-- joins by. Free-text categories are where a report silently splits in two.

SELECT 'patients.sex' AS field, coalesce(sex, '(NULL)') AS value, count(*) AS rows
FROM clinical.patients
GROUP BY sex
UNION ALL
SELECT 'encounters.visit_type', coalesce(visit_type, '(NULL)'), count(*)
FROM clinical.encounters
GROUP BY visit_type
UNION ALL
SELECT 'encounters.admission_source', coalesce(admission_source, '(NULL)'), count(*)
FROM clinical.encounters
GROUP BY admission_source
UNION ALL
SELECT 'encounters.discharge_disposition', coalesce(discharge_disposition, '(NULL)'), count(*)
FROM clinical.encounters
GROUP BY discharge_disposition
UNION ALL
SELECT 'billing.payment_status', coalesce(payment_status, '(NULL)'), count(*)
FROM clinical.billing
GROUP BY payment_status
UNION ALL
SELECT 'billing.payer_type', coalesce(payer_type, '(NULL)'), count(*)
FROM clinical.billing
GROUP BY payer_type
UNION ALL
SELECT 'diagnoses.is_primary', coalesce(is_primary::text, '(NULL)'), count(*)
FROM clinical.diagnoses
GROUP BY is_primary
UNION ALL
SELECT 'providers.active', coalesce(active::text, '(NULL)'), count(*)
FROM clinical.providers
GROUP BY active
UNION ALL
SELECT 'specialties.specialty_name', coalesce(specialty_name, '(NULL)'), count(*)
FROM clinical.specialties
GROUP BY specialty_name
UNION ALL
SELECT 'departments.department_name', coalesce(department_name, '(NULL)'), count(*)
FROM clinical.departments
GROUP BY department_name
ORDER BY field, rows DESC;

-- Free-text columns: how many distinct values there are as stored, and how many
-- remain once case and surrounding spaces are ignored. A gap between the two
-- means one category is spelled more than one way. padded_rows counts values
-- with leading or trailing spaces.
WITH text_values AS (
    SELECT 'specialties.specialty_name' AS field, specialty_name AS value FROM clinical.specialties
    UNION ALL SELECT 'departments.department_name', department_name FROM clinical.departments
    UNION ALL SELECT 'departments.hospital_name', hospital_name FROM clinical.departments
    UNION ALL SELECT 'patients.city', city FROM clinical.patients
    UNION ALL SELECT 'patients.region', region FROM clinical.patients
    UNION ALL SELECT 'patients.sex', sex FROM clinical.patients
    UNION ALL SELECT 'encounters.visit_type', visit_type FROM clinical.encounters
    UNION ALL SELECT 'encounters.admission_source', admission_source FROM clinical.encounters
    UNION ALL SELECT 'encounters.discharge_disposition', discharge_disposition FROM clinical.encounters
    UNION ALL SELECT 'billing.payer_type', payer_type FROM clinical.billing
    UNION ALL SELECT 'billing.payment_status', payment_status FROM clinical.billing
    UNION ALL SELECT 'diagnoses.icd10_code', icd10_code FROM clinical.diagnoses
    UNION ALL SELECT 'procedures.cpt_code', cpt_code FROM clinical.procedures
)
SELECT
    field,
    count(DISTINCT value) AS distinct_as_stored,
    count(DISTINCT lower(btrim(value))) AS distinct_ignoring_case_and_spaces,
    count(*) FILTER (WHERE value <> btrim(value)) AS padded_rows
FROM text_values
GROUP BY field
ORDER BY field;
