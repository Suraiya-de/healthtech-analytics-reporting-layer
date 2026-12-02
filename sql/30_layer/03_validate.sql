-- Checks the build against the source before it is allowed to replace the live
-- layer. Returns one row: failed_checks and a readable detail string.
\set ON_ERROR_STOP on

WITH deduplicated_bills AS (
    SELECT DISTINCT ON (b.encounter_id, b.charge_amount, b.paid_amount, b.billed_at)
        b.encounter_id,
        b.charge_amount
    FROM clinical.billing AS b
    JOIN clinical.encounters AS e ON e.encounter_id = b.encounter_id
    ORDER BY
        b.encounter_id,
        b.charge_amount,
        b.paid_amount,
        b.billed_at,
        b.billing_id
),
checks AS (
    SELECT
        'fact_encounter rows' AS check_name,
        (SELECT count(*) FROM clinical.encounters WHERE admission_date IS NOT NULL) AS expected,
        (SELECT count(*) FROM :sch.fact_encounter) AS actual
    UNION ALL
    SELECT
        'fact_diagnosis rows',
        (SELECT count(*) FROM clinical.diagnoses d JOIN clinical.encounters e ON e.encounter_id = d.encounter_id),
        (SELECT count(*) FROM :sch.fact_diagnosis)
    UNION ALL
    SELECT
        'fact_procedure rows',
        (SELECT count(*) FROM clinical.procedures p JOIN clinical.encounters e ON e.encounter_id = p.encounter_id),
        (SELECT count(*) FROM :sch.fact_procedure)
    UNION ALL
    SELECT
        'fact_billing encounters',
        (SELECT count(DISTINCT encounter_id) FROM deduplicated_bills),
        (SELECT count(*) FROM :sch.fact_billing)
    UNION ALL
    SELECT
        'billing charge total',
        (SELECT round(coalesce(sum(charge_amount), 0), 2) FROM deduplicated_bills),
        (SELECT round(coalesce(sum(charge_amount), 0), 2) FROM :sch.fact_billing)
    UNION ALL
    SELECT
        'charge split into paid, written off and outstanding',
        (SELECT count(*) FROM :sch.fact_billing
          WHERE charge_amount <> paid_amount + written_off_amount + outstanding_amount),
        0
    UNION ALL
    SELECT
        'readmission flags on ineligible discharges',
        (SELECT count(*) FROM :sch.fact_encounter
          WHERE is_readmission_30d IS NOT NULL
            AND (is_open
                 OR patient_key = -1
                 OR coalesce(discharge_disposition, '') = 'planned_readmission')),
        0
    UNION ALL
    SELECT
        'eligible discharges with no flag',
        (SELECT count(*) FROM :sch.fact_encounter
          WHERE is_readmission_30d IS NULL
            AND NOT is_open
            AND patient_key <> -1
            AND coalesce(discharge_disposition, '') <> 'planned_readmission'),
        0
    UNION ALL
    SELECT
        'literal return flag set exactly on closed discharges of known patients',
        (SELECT count(*) FROM :sch.fact_encounter
          WHERE (is_return_30d_literal IS NULL) <> (is_open OR patient_key = -1)),
        0
    UNION ALL
    SELECT
        'summary encounters equal fact rows',
        (SELECT count(*) FROM :sch.fact_encounter),
        (SELECT coalesce(sum(encounters), 0) FROM :sch.agg_specialty_month)
    UNION ALL
    SELECT
        'revenue summary equals billing total',
        (SELECT round(coalesce(sum(charge_amount), 0), 2) FROM :sch.fact_billing),
        (SELECT round(coalesce(sum(charge_amount), 0), 2) FROM :sch.agg_specialty_month_revenue)
    UNION ALL
    SELECT
        'pair summary encounter total',
        (SELECT count(*) FROM (
            SELECT DISTINCT dg.encounter_key, dg.icd10_code, pr.cpt_code
            FROM :sch.fact_diagnosis AS dg
            JOIN :sch.fact_procedure AS pr ON pr.encounter_key = dg.encounter_key
        ) AS distinct_pairs),
        (SELECT coalesce(sum(encounters), 0) FROM :sch.agg_diagnosis_procedure)
    UNION ALL
    SELECT
        'patient dimension rows',
        (SELECT count(*) + 1 FROM clinical.patients),
        (SELECT count(*) FROM :sch.dim_patient)
)
SELECT
    count(*) FILTER (WHERE actual <> expected) AS failed_checks,
    coalesce(
        string_agg(
            check_name || ': expected ' || expected || ', got ' || actual,
            '; '
        ) FILTER (WHERE actual <> expected),
        ''
    ) AS detail
FROM checks;
