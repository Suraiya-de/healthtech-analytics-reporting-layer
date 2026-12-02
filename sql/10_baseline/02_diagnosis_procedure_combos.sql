-- Q2: diagnosis and procedure codes that occur on the same encounter.
-- Counted in distinct encounters, so a code repeated within one encounter
-- does not inflate a pair.
SELECT
    d.icd10_code,
    min(d.icd10_description) AS icd10_description,
    pr.cpt_code,
    min(pr.cpt_description) AS cpt_description,
    count(DISTINCT d.encounter_id) AS encounters
FROM clinical.diagnoses AS d
JOIN clinical.procedures AS pr
    ON pr.encounter_id = d.encounter_id
WHERE d.icd10_code IS NOT NULL
  AND pr.cpt_code IS NOT NULL
GROUP BY
    d.icd10_code,
    pr.cpt_code
ORDER BY
    encounters DESC
LIMIT 25;
