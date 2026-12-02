-- Duplicate records and identifier formatting.

WITH encounter_groups AS (
    SELECT
        patient_id,
        provider_id,
        admission_date,
        visit_type,
        count(*) AS rows_in_group
    FROM clinical.encounters
    GROUP BY
        patient_id,
        provider_id,
        admission_date,
        visit_type
    HAVING count(*) > 1
),
billing_groups AS (
    SELECT
        encounter_id,
        count(*) AS rows_in_group
    FROM clinical.billing
    GROUP BY
        encounter_id
    HAVING count(*) > 1
),
primary_diagnosis_groups AS (
    SELECT
        encounter_id,
        count(*) AS rows_in_group
    FROM clinical.diagnoses
    WHERE is_primary
    GROUP BY
        encounter_id
    HAVING count(*) > 1
),
patient_candidates AS (
    SELECT
        lower(btrim(first_name)) AS first_name,
        lower(btrim(last_name)) AS last_name,
        date_of_birth,
        count(*) AS rows_in_group
    FROM clinical.patients
    GROUP BY
        1, 2, 3
    HAVING count(*) > 1
)
SELECT
    'encounter groups with the same patient, provider, day and type' AS check_name,
    count(*)::text AS groups,
    (coalesce(sum(rows_in_group), 0) - count(*))::text AS extra_rows
FROM encounter_groups
UNION ALL
SELECT
    'encounters with more than one billing row',
    count(*)::text,
    (coalesce(sum(rows_in_group), 0) - count(*))::text
FROM billing_groups
UNION ALL
SELECT
    'encounters with more than one primary diagnosis',
    count(*)::text,
    (coalesce(sum(rows_in_group), 0) - count(*))::text
FROM primary_diagnosis_groups
UNION ALL
SELECT
    'patient groups sharing a name and date of birth',
    count(*)::text,
    (coalesce(sum(rows_in_group), 0) - count(*))::text
FROM patient_candidates;

SELECT
    'ICD-10 codes with surrounding whitespace' AS check_name,
    count(*)::text AS rows_affected
FROM clinical.diagnoses
WHERE icd10_code <> btrim(icd10_code)
UNION ALL
SELECT
    'ICD-10 codes not in upper case',
    count(*)::text
FROM clinical.diagnoses
WHERE icd10_code <> upper(icd10_code)
UNION ALL
SELECT
    'ICD-10 codes carrying more than one description',
    count(*)::text
FROM (
    SELECT icd10_code
    FROM clinical.diagnoses
    GROUP BY icd10_code
    HAVING count(DISTINCT icd10_description) > 1
) AS varying_codes
UNION ALL
SELECT
    'CPT codes with surrounding whitespace',
    count(*)::text
FROM clinical.procedures
WHERE cpt_code <> btrim(cpt_code)
UNION ALL
SELECT
    'CPT codes carrying more than one description',
    count(*)::text
FROM (
    SELECT cpt_code
    FROM clinical.procedures
    GROUP BY cpt_code
    HAVING count(DISTINCT cpt_description) > 1
) AS varying_codes
UNION ALL
SELECT
    'NPIs shared by more than one provider',
    count(*)::text
FROM (
    SELECT npi
    FROM clinical.providers
    WHERE npi IS NOT NULL
    GROUP BY npi
    HAVING count(*) > 1
) AS shared_npis
UNION ALL
SELECT
    'patient names with surrounding whitespace',
    count(*)::text
FROM clinical.patients
WHERE first_name <> btrim(first_name)
   OR last_name <> btrim(last_name);
