-- Whether the procedure on an encounter has any clinical relationship to the
-- diagnosis on the same encounter.

SELECT
    pr.cpt_code,
    min(pr.cpt_description) AS cpt_description,
    count(*) AS pairs
FROM clinical.procedures AS pr
JOIN clinical.diagnoses AS d ON d.encounter_id = pr.encounter_id
WHERE d.icd10_code = 'O80'
GROUP BY
    pr.cpt_code
ORDER BY
    pairs DESC
LIMIT 8;

SELECT
    d.icd10_code,
    min(d.icd10_description) AS icd10_description,
    count(*) AS pairs
FROM clinical.procedures AS pr
JOIN clinical.diagnoses AS d ON d.encounter_id = pr.encounter_id
WHERE pr.cpt_code = '27130'
GROUP BY
    d.icd10_code
ORDER BY
    pairs DESC
LIMIT 8;

SELECT
    pr.cpt_code,
    min(pr.cpt_description) AS cpt_description,
    count(DISTINCT d.icd10_code) AS distinct_diagnoses,
    count(*) AS diagnosis_rows
FROM clinical.procedures AS pr
JOIN clinical.diagnoses AS d ON d.encounter_id = pr.encounter_id
GROUP BY
    pr.cpt_code
ORDER BY
    diagnosis_rows DESC
LIMIT 10;

SELECT
    count(*) AS encounters_with_procedure_and_diagnosis,
    count(DISTINCT pr.encounter_id) AS encounters
FROM clinical.procedures AS pr
JOIN clinical.diagnoses AS d ON d.encounter_id = pr.encounter_id;
