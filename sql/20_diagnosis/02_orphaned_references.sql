-- References that point at a parent row which does not exist.
-- The schema declares no foreign keys, so nothing has enforced these.

SELECT
    'encounters.patient_id' AS relationship,
    count(*) AS orphan_rows,
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.encounters), 2) AS pct_of_child
FROM clinical.encounters AS e
WHERE NOT EXISTS (
    SELECT 1 FROM clinical.patients AS p WHERE p.patient_id = e.patient_id
)
UNION ALL
SELECT
    'encounters.provider_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.encounters), 2)
FROM clinical.encounters AS e
WHERE NOT EXISTS (
    SELECT 1 FROM clinical.providers AS p WHERE p.provider_id = e.provider_id
)
UNION ALL
SELECT
    'encounters.department_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.encounters), 2)
FROM clinical.encounters AS e
WHERE e.department_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM clinical.departments AS d WHERE d.department_id = e.department_id
)
UNION ALL
SELECT
    'encounters.specialty_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.encounters), 2)
FROM clinical.encounters AS e
WHERE e.specialty_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM clinical.specialties AS s WHERE s.specialty_id = e.specialty_id
)
UNION ALL
SELECT
    'diagnoses.encounter_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.diagnoses), 2)
FROM clinical.diagnoses AS dg
WHERE NOT EXISTS (
    SELECT 1 FROM clinical.encounters AS e WHERE e.encounter_id = dg.encounter_id
)
UNION ALL
SELECT
    'procedures.encounter_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.procedures), 2)
FROM clinical.procedures AS pr
WHERE NOT EXISTS (
    SELECT 1 FROM clinical.encounters AS e WHERE e.encounter_id = pr.encounter_id
)
UNION ALL
SELECT
    'procedures.provider_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.procedures), 2)
FROM clinical.procedures AS pr
WHERE pr.provider_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM clinical.providers AS p WHERE p.provider_id = pr.provider_id
)
UNION ALL
SELECT
    'billing.encounter_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.billing), 2)
FROM clinical.billing AS b
WHERE NOT EXISTS (
    SELECT 1 FROM clinical.encounters AS e WHERE e.encounter_id = b.encounter_id
)
UNION ALL
SELECT
    'providers.department_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.providers), 2)
FROM clinical.providers AS p
WHERE p.department_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM clinical.departments AS d WHERE d.department_id = p.department_id
)
UNION ALL
SELECT
    'providers.specialty_id',
    count(*),
    round(100.0 * count(*) / (SELECT count(*) FROM clinical.providers), 2)
FROM clinical.providers AS p
WHERE p.specialty_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM clinical.specialties AS s WHERE s.specialty_id = p.specialty_id
)
ORDER BY orphan_rows DESC;
