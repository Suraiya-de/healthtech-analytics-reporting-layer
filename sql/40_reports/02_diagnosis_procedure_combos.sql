-- Q2: diagnosis and procedure pairs across the network.
--
-- Data warning (finding 1, docs/findings.md): in this extract every CPT code
-- appears with all 37 ICD-10 codes at near-identical frequency, so these pairs
-- carry no clinical signal. The report is built as the brief asks; any output
-- shown to Dr. Mensah must carry this warning.
SELECT
    dg.icd10_code,
    min(dg.icd10_description) AS icd10_description,
    pr.cpt_code,
    min(pr.cpt_description) AS cpt_description,
    count(DISTINCT dg.encounter_key) AS encounters
FROM reporting.fact_diagnosis AS dg
JOIN reporting.fact_procedure AS pr ON pr.encounter_key = dg.encounter_key
WHERE dg.icd10_code IS NOT NULL
  AND pr.cpt_code IS NOT NULL
GROUP BY
    dg.icd10_code,
    pr.cpt_code
ORDER BY
    encounters DESC
LIMIT 25;
