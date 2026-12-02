-- Q2: diagnosis and procedure pairs across the network.
--
-- Data warning (finding 1, docs/findings.md): in this extract every CPT code
-- appears with all 37 ICD-10 codes at near-identical frequency, so these pairs
-- carry no clinical signal. The report is built as the brief asks, and the
-- warning travels in the output so no copy of it can lose it.
SELECT
    icd10_code,
    icd10_description,
    cpt_code,
    cpt_description,
    encounters,
    'Not clinical evidence: procedures in this extract are unrelated to diagnoses (docs/findings.md, finding 1)' AS data_warning
FROM reporting.agg_diagnosis_procedure
ORDER BY
    encounters DESC,
    icd10_code,
    cpt_code
LIMIT 25;
