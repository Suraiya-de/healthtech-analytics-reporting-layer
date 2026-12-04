-- Data health checks for one layer build.
-- Returns one row per check with a status of PASS, WARN, FAIL or INFO, so the
-- same query gates a refresh and produces the morning page.
--
--   psql -v sch=reporting_build -f 01_health_checks.sql
\set ON_ERROR_STOP on

WITH metrics AS (
    SELECT
        'encounters whose patient or provider resolves but mapped to unknown' AS check_name,
        'integrity' AS category,
        (
            (
                SELECT count(*)
                FROM :sch.fact_encounter AS f
                JOIN clinical.encounters AS e ON e.encounter_id = f.encounter_key
                JOIN clinical.patients AS p ON p.patient_id = e.patient_id
                WHERE f.patient_key = -1
            )
            + (
                SELECT count(*)
                FROM :sch.fact_encounter AS f
                JOIN clinical.encounters AS e ON e.encounter_id = f.encounter_key
                JOIN clinical.providers AS pr ON pr.provider_id = e.provider_id
                WHERE f.provider_key = -1
            )
        )::numeric AS value,
        'rows' AS unit,
        'max' AS direction,
        0::numeric AS warn_level,
        0::numeric AS fail_level,
        'a reference that resolves in the source must never become unknown' AS note
    UNION ALL
    SELECT
        'encounters sourced from a missing patient or provider',
        'source',
        count(*)::numeric,
        'rows',
        'info', 0::numeric, 0::numeric,
        'inherited from the source, kept at key -1'
    FROM :sch.fact_encounter
    WHERE patient_key = -1 OR provider_key = -1
    UNION ALL
    SELECT
        'eligible discharges with no readmission answer',
        'completeness',
        count(*)::numeric,
        'rows',
        'max', 0::numeric, 0::numeric,
        'every eligible discharge is true or false'
    FROM :sch.fact_encounter
    WHERE is_readmission_30d IS NULL
      AND NOT is_open
      AND patient_key <> -1
      AND coalesce(discharge_disposition, '') <> 'planned_readmission'
    UNION ALL
    SELECT
        'bills where charge is not paid plus written off plus outstanding',
        'integrity',
        count(*)::numeric,
        'rows',
        'max', 0::numeric, 0::numeric,
        ''
    FROM :sch.fact_billing
    WHERE charge_amount <> paid_amount + written_off_amount + outstanding_amount
    UNION ALL
    SELECT
        'difference between summary encounters and fact rows',
        'integrity',
        abs(
            (SELECT count(*) FROM :sch.fact_encounter)
            - (SELECT coalesce(sum(encounters), 0) FROM :sch.agg_specialty_month)
        )::numeric,
        'rows',
        'max', 0::numeric, 0::numeric,
        ''
    UNION ALL
    SELECT
        'bill rows whose encounter is absent',
        'integrity',
        count(*)::numeric,
        'rows',
        'max', 0::numeric, 0::numeric,
        ''
    FROM :sch.fact_billing AS b
    WHERE NOT EXISTS (
        SELECT 1 FROM :sch.fact_encounter AS f WHERE f.encounter_key = b.encounter_key
    )
    UNION ALL
    SELECT
        'encounters with more than one bill after deduplication',
        'integrity',
        count(*)::numeric,
        'rows',
        'max', 0::numeric, 0::numeric,
        ''
    FROM (
        SELECT encounter_key
        FROM :sch.fact_billing
        GROUP BY encounter_key
        HAVING count(*) > 1
    ) AS repeated
    UNION ALL
    SELECT
        'months covered by the layer',
        'coverage',
        (SELECT count(DISTINCT month_key) FROM :sch.agg_specialty_month)::numeric,
        'months',
        'min', 24::numeric, 24::numeric,
        'the extract spans 24 months'
    UNION ALL
    SELECT
        'encounters carrying a department',
        'coverage',
        round(100.0 * count(*) FILTER (WHERE department_key <> -1) / count(*), 1),
        'percent',
        'min', 50::numeric, 45::numeric,
        'department exists from 2025-07 only'
    FROM :sch.fact_encounter
    UNION ALL
    SELECT
        'bills marked paid with nothing paid',
        'money',
        round(100.0 * count(*) FILTER (WHERE coalesce(paid_amount, 0) = 0) / nullif(count(*), 0), 1),
        'percent',
        'max', 18::numeric, 25::numeric,
        -- PASS here is a drift check on an accepted defect, not a clean result.
        'known defect (finding 3), not clean: PASS means no drift from the 16.7% found at diagnosis; warns above 18, fails above 25'
    FROM :sch.fact_billing
    WHERE payment_status = 'paid'
    UNION ALL
    SELECT
        'negative bills',
        'money',
        round(100.0 * count(*) / nullif((SELECT count(*) FROM :sch.fact_billing), 0), 2),
        'percent',
        'max', 1::numeric, 2::numeric,
        'treated as refunds'
    FROM :sch.fact_billing
    WHERE charge_amount < 0
    UNION ALL
    SELECT
        'patients with an expired discharge and later visits',
        'definitions',
        count(DISTINCT earlier.patient_key)::numeric,
        'patients',
        'info', 0::numeric, 0::numeric,
        'open question: owner is the clinical system team (memo recommendation 3); no mortality figure is published until they answer'
    FROM :sch.fact_encounter AS earlier
    JOIN :sch.fact_encounter AS later
        ON later.patient_key = earlier.patient_key
       AND later.encounter_key <> earlier.encounter_key
       AND later.admission_date_key > earlier.discharge_date_key
    WHERE earlier.discharge_disposition = 'expired'
    UNION ALL
    SELECT
        'procedure codes that pair with every diagnosis code',
        'definitions',
        count(*)::numeric,
        'codes',
        'info', 0::numeric, 0::numeric,
        'procedures unrelated to diagnoses; question 2 is flagged'
    FROM (
        SELECT cpt_code
        FROM :sch.agg_diagnosis_procedure
        GROUP BY cpt_code
        HAVING count(DISTINCT icd10_code) = (
            SELECT count(DISTINCT icd10_code) FROM :sch.agg_diagnosis_procedure
        )
    ) AS uniform_codes
    UNION ALL
    SELECT
        'hours since the layer was built',
        'freshness',
        round(extract(epoch FROM (
            now() - (SELECT max(refreshed_at) FROM :sch.refresh_metadata)
        )) / 3600, 1),
        'hours',
        'max', 26::numeric, 36::numeric,
        'the layer is as fresh as the last rebuild'
)
SELECT
    check_name,
    category,
    value,
    unit,
    CASE direction
        WHEN 'max' THEN
            CASE
                WHEN value > fail_level THEN 'FAIL'
                WHEN value > warn_level THEN 'WARN'
                ELSE 'PASS'
            END
        WHEN 'min' THEN
            CASE
                WHEN value < fail_level THEN 'FAIL'
                WHEN value < warn_level THEN 'WARN'
                ELSE 'PASS'
            END
        ELSE 'INFO'
    END AS status,
    note
FROM metrics
ORDER BY
    CASE
        WHEN direction = 'max' AND value > fail_level THEN 1
        WHEN direction = 'min' AND value < fail_level THEN 1
        WHEN direction = 'max' AND value > warn_level THEN 2
        WHEN direction = 'min' AND value < warn_level THEN 2
        WHEN direction = 'info' THEN 3
        ELSE 4
    END,
    check_name;
