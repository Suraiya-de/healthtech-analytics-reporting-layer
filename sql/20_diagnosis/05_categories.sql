-- Every distinct value in every category column reports depend on.
-- Free-text categories are where a report silently splits in two.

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
ORDER BY field, rows DESC;
