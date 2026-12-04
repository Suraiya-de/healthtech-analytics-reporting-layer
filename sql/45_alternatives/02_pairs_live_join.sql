-- Q2 as first built: pairs counted live by joining the two bridges at query
-- time. Kept only so the ADR-004 amendment can be re-measured; the shipped
-- report reads agg_diagnosis_procedure instead.
-- encounter_key is the source encounter_id carried over unchanged
-- (sql/30_layer/02_load.sql), so counting distinct encounter_key here counts
-- the same encounters as count(DISTINCT encounter_id) in the baseline query.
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
