-- Build the reporting tables from clinical.* into :sch.
-- Reads the clinical schema only; every write goes to the build schema.
\set ON_ERROR_STOP on
\timing on
SET search_path TO clinical, public;

INSERT INTO :sch.dim_date (date_key, full_date, year, month, month_start, month_key, quarter, day_name)
SELECT
    to_char(day, 'YYYYMMDD')::integer,
    day::date,
    extract(year FROM day)::integer,
    extract(month FROM day)::integer,
    date_trunc('month', day)::date,
    to_char(day, 'YYYYMM')::integer * 100 + 1,
    extract(quarter FROM day)::integer,
    trim(to_char(day, 'Day'))
FROM generate_series(
    (SELECT min(admission_date) FROM clinical.encounters) - interval '1 month',
    (SELECT greatest(
        max(admission_date),
        (SELECT max(billed_at) FROM clinical.billing),
        (SELECT max(performed_at) FROM clinical.procedures)
    ) FROM clinical.encounters) + interval '1 month',
    interval '1 day'
) AS day;

INSERT INTO :sch.dim_specialty (specialty_key, specialty_name)
SELECT -1, 'Unknown'
UNION ALL
SELECT specialty_id, btrim(specialty_name)
FROM clinical.specialties;

INSERT INTO :sch.dim_department (department_key, department_name, hospital_id, hospital_name)
SELECT -1, 'Unknown', NULL, NULL
UNION ALL
SELECT department_id, btrim(department_name), hospital_id, btrim(hospital_name)
FROM clinical.departments;

-- Sex arrives in six spellings plus 1/2 codes we have no codebook for. Only
-- the unambiguous spellings are mapped; everything else stays unknown rather
-- than guessed.
INSERT INTO :sch.dim_patient (patient_key, patient_id, sex, birth_date, city, region, registered_at)
SELECT -1, NULL, 'U', NULL, NULL, NULL, NULL
UNION ALL
SELECT
    patient_id,
    patient_id,
    CASE
        WHEN lower(btrim(sex)) IN ('f', 'female') THEN 'F'
        WHEN lower(btrim(sex)) IN ('m', 'male') THEN 'M'
        ELSE 'U'
    END,
    date_of_birth,
    btrim(city),
    btrim(region),
    registered_at
FROM clinical.patients;

INSERT INTO :sch.dim_provider (provider_key, provider_id, full_name, specialty_key, active, hired_at)
SELECT -1, NULL, 'Unknown', -1, NULL, NULL
UNION ALL
SELECT
    p.provider_id,
    p.provider_id,
    btrim(p.full_name),
    coalesce(s.specialty_key, -1),
    p.active,
    p.hired_at
FROM clinical.providers AS p
LEFT JOIN :sch.dim_specialty AS s ON s.specialty_key = p.specialty_id;

INSERT INTO :sch.fact_encounter (
    encounter_key, encounter_id, patient_key, provider_key, department_key, specialty_key,
    admission_date_key, discharge_date_key, visit_type, admission_source,
    discharge_disposition, length_of_stay_days, is_open, is_readmission_30d,
    is_return_30d_literal
)
SELECT
    e.encounter_id,
    e.encounter_id,
    coalesce(p.patient_key, -1),
    coalesce(pr.provider_key, -1),
    coalesce(dp.department_key, -1),
    coalesce(sp.specialty_key, -1),
    to_char(e.admission_date, 'YYYYMMDD')::integer,
    CASE WHEN e.discharge_date IS NOT NULL THEN to_char(e.discharge_date, 'YYYYMMDD')::integer END,
    e.visit_type,
    e.admission_source,
    e.discharge_disposition,
    CASE WHEN e.discharge_date IS NOT NULL THEN e.discharge_date - e.admission_date END,
    e.discharge_date IS NULL,
    NULL,
    NULL
FROM clinical.encounters AS e
LEFT JOIN :sch.dim_patient AS p ON p.patient_key = e.patient_id
LEFT JOIN :sch.dim_provider AS pr ON pr.provider_key = e.provider_id
LEFT JOIN :sch.dim_department AS dp ON dp.department_key = e.department_id
LEFT JOIN :sch.dim_specialty AS sp ON sp.specialty_key = e.specialty_id
WHERE e.admission_date IS NOT NULL;

-- Readmission per ADR-006: the first inpatient or emergency visit after the
-- discharge starts more than 0 and at most 30 days later. Open and planned
-- discharges stay NULL, so they read as "not eligible" rather than as a zero.
-- Encounters whose patient is missing from the source share key -1, so they
-- are left out; otherwise unrelated people would readmit each other. The
-- encounter itself is excluded because some source rows end before they
-- start (finding 7), which would otherwise make a visit its own return.
-- Date keys are YYYYMMDD integers, so they order the same way as the dates.
WITH eligible AS (
    SELECT
        encounter_key,
        patient_key,
        discharge_date_key
    FROM :sch.fact_encounter
    WHERE NOT is_open
      AND patient_key <> -1
      AND coalesce(discharge_disposition, '') <> 'planned_readmission'
),
next_acute AS (
    SELECT
        e.encounter_key,
        e.discharge_date_key,
        (
            SELECT min(later.admission_date_key)
            FROM :sch.fact_encounter AS later
            WHERE later.patient_key = e.patient_key
              AND later.encounter_key <> e.encounter_key
              AND later.admission_date_key > e.discharge_date_key
              AND later.visit_type IN ('inpatient', 'emergency')
        ) AS next_admission_key
    FROM eligible AS e
)
-- Every eligible discharge gets a value: false where no acute return follows,
-- so "not readmitted" and "not eligible" stay distinguishable.
UPDATE :sch.fact_encounter AS f
SET is_readmission_30d = coalesce(next_day.full_date - discharge_day.full_date <= 30, false)
FROM next_acute AS n
JOIN :sch.dim_date AS discharge_day ON discharge_day.date_key = n.discharge_date_key
LEFT JOIN :sch.dim_date AS next_day ON next_day.date_key = n.next_admission_key
WHERE f.encounter_key = n.encounter_key;

-- The brief's literal wording, kept as a sensitivity line beside the rule
-- above (ADR-006): any later visit of any type, 1 to 30 days after any closed
-- discharge, planned or not. Matches sql/20_diagnosis/08_consistency.sql.
WITH closed_discharges AS (
    SELECT
        encounter_key,
        patient_key,
        discharge_date_key
    FROM :sch.fact_encounter
    WHERE NOT is_open
      AND patient_key <> -1
),
next_visit AS (
    SELECT
        c.encounter_key,
        c.discharge_date_key,
        (
            SELECT min(later.admission_date_key)
            FROM :sch.fact_encounter AS later
            WHERE later.patient_key = c.patient_key
              AND later.encounter_key <> c.encounter_key
              AND later.admission_date_key > c.discharge_date_key
        ) AS next_admission_key
    FROM closed_discharges AS c
)
UPDATE :sch.fact_encounter AS f
SET is_return_30d_literal = coalesce(next_day.full_date - discharge_day.full_date <= 30, false)
FROM next_visit AS n
JOIN :sch.dim_date AS discharge_day ON discharge_day.date_key = n.discharge_date_key
LEFT JOIN :sch.dim_date AS next_day ON next_day.date_key = n.next_admission_key
WHERE f.encounter_key = n.encounter_key;

INSERT INTO :sch.fact_diagnosis (
    diagnosis_key, encounter_key, icd10_code, icd10_description, is_primary, diagnosed_date_key
)
SELECT
    d.diagnosis_id,
    d.encounter_id,
    btrim(d.icd10_code),
    d.icd10_description,
    d.is_primary,
    to_char(d.diagnosed_at, 'YYYYMMDD')::integer
FROM clinical.diagnoses AS d
JOIN clinical.encounters AS e ON e.encounter_id = d.encounter_id;

INSERT INTO :sch.fact_procedure (
    procedure_key, encounter_key, cpt_code, cpt_description, performed_date_key, provider_key
)
SELECT
    pr.procedure_id,
    pr.encounter_id,
    btrim(pr.cpt_code),
    pr.cpt_description,
    to_char(pr.performed_at, 'YYYYMMDD')::integer,
    coalesce(p.provider_key, -1)
FROM clinical.procedures AS pr
JOIN clinical.encounters AS e ON e.encounter_id = pr.encounter_id
LEFT JOIN :sch.dim_provider AS p ON p.provider_key = pr.provider_id;

-- 421 encounters carry the same bill twice. The dedupe key is the bill's own
-- values, so a genuinely separate charge with a different amount survives.
WITH deduplicated_bills AS (
    SELECT DISTINCT ON (encounter_id, charge_amount, paid_amount, billed_at)
        billing_id,
        encounter_id,
        charge_amount,
        payer_type,
        billed_at,
        paid_amount,
        payment_status
    FROM clinical.billing
    ORDER BY
        encounter_id,
        charge_amount,
        paid_amount,
        billed_at,
        billing_id
),
classified_bills AS (
    SELECT
        billing_id,
        encounter_id,
        charge_amount,
        paid_amount,
        payer_type,
        billed_at,
        payment_status,
        CASE WHEN payment_status = 'written_off' THEN charge_amount - paid_amount ELSE 0 END AS written_off_amount,
        CASE WHEN payment_status = 'written_off' THEN 0 ELSE charge_amount - paid_amount END AS outstanding_amount
    FROM deduplicated_bills
),
per_encounter AS (
    SELECT
        encounter_id,
        min(billing_id) AS billing_key,
        sum(charge_amount) AS charge_amount,
        sum(paid_amount) AS paid_amount,
        sum(written_off_amount) AS written_off_amount,
        sum(outstanding_amount) AS outstanding_amount,
        max(payer_type) AS payer_type,
        max(payment_status) AS payment_status,
        max(billed_at) AS billed_at
    FROM classified_bills
    GROUP BY
        encounter_id
)
INSERT INTO :sch.fact_billing (
    billing_key, encounter_key, charge_amount, paid_amount, written_off_amount,
    outstanding_amount, payer_type, payment_status, billed_date_key
)
SELECT
    b.billing_key,
    b.encounter_id,
    b.charge_amount,
    b.paid_amount,
    b.written_off_amount,
    b.outstanding_amount,
    b.payer_type,
    b.payment_status,
    to_char(b.billed_at, 'YYYYMMDD')::integer
FROM per_encounter AS b
JOIN :sch.fact_encounter AS f ON f.encounter_key = b.encounter_id;

-- One provider location per month: the department where that provider saw the
-- most encounters that month. Months with no observation produce no row, which
-- is how the report shows "unknown" instead of inventing a location.
WITH provider_month_department AS (
    SELECT
        e.provider_id,
        date_trunc('month', e.admission_date)::date AS month_start,
        e.department_id,
        count(*) AS encounters
    FROM clinical.encounters AS e
    WHERE e.department_id IS NOT NULL
      AND e.provider_id IS NOT NULL
      AND e.admission_date IS NOT NULL
    GROUP BY
        e.provider_id,
        date_trunc('month', e.admission_date)::date,
        e.department_id
),
dominant_department AS (
    SELECT DISTINCT ON (provider_id, month_start)
        provider_id,
        month_start,
        department_id
    FROM provider_month_department
    ORDER BY
        provider_id,
        month_start,
        encounters DESC,
        department_id
),
runs AS (
    SELECT
        provider_id,
        department_id,
        month_start,
        month_start - (row_number() OVER (
            PARTITION BY provider_id, department_id ORDER BY month_start
        ) * interval '1 month') AS run_id
    FROM dominant_department
),
periods AS (
    SELECT
        provider_id,
        department_id,
        min(month_start) AS valid_from,
        (max(month_start) + interval '1 month' - interval '1 day')::date AS valid_to
    FROM runs
    GROUP BY
        provider_id,
        department_id,
        run_id
)
INSERT INTO :sch.dim_provider_department (provider_key, department_key, valid_from, valid_to, source, confidence)
SELECT
    periods.provider_id,
    periods.department_id,
    periods.valid_from,
    periods.valid_to,
    'encounter_observed',
    'medium'
FROM periods;

INSERT INTO :sch.agg_specialty_month (month_key, specialty_key, visit_type, encounters, patients)
SELECT
    d.month_key,
    f.specialty_key,
    f.visit_type,
    count(*),
    count(DISTINCT f.patient_key)
FROM :sch.fact_encounter AS f
JOIN :sch.dim_date AS d ON d.date_key = f.admission_date_key
GROUP BY
    d.month_key,
    f.specialty_key,
    f.visit_type;

INSERT INTO :sch.agg_specialty_month_revenue (
    month_key, specialty_key, billed_encounters, charge_amount,
    paid_amount, written_off_amount, outstanding_amount
)
SELECT
    d.month_key,
    f.specialty_key,
    count(DISTINCT b.encounter_key),
    sum(b.charge_amount),
    sum(b.paid_amount),
    sum(b.written_off_amount),
    sum(b.outstanding_amount)
FROM :sch.fact_billing AS b
JOIN :sch.fact_encounter AS f ON f.encounter_key = b.encounter_key
JOIN :sch.dim_date AS d ON d.date_key = b.billed_date_key
GROUP BY
    d.month_key,
    f.specialty_key;

-- Pair counts are pre-computed because the live join over the two bridges
-- misses the 2 s budget at 3x scale. Measurements in the ADR-004 amendment.
INSERT INTO :sch.agg_diagnosis_procedure (
    icd10_code, cpt_code, icd10_description, cpt_description, encounters
)
SELECT
    dg.icd10_code,
    pr.cpt_code,
    min(dg.icd10_description),
    min(pr.cpt_description),
    count(DISTINCT dg.encounter_key)
FROM :sch.fact_diagnosis AS dg
JOIN :sch.fact_procedure AS pr ON pr.encounter_key = dg.encounter_key
WHERE dg.icd10_code IS NOT NULL
  AND pr.cpt_code IS NOT NULL
GROUP BY
    dg.icd10_code,
    pr.cpt_code;

INSERT INTO :sch.refresh_metadata (refreshed_at, source_database, encounters, patients)
SELECT
    now(),
    current_database(),
    (SELECT count(*) FROM :sch.fact_encounter),
    (SELECT count(*) FROM :sch.dim_patient);

ANALYZE :sch.dim_date;
ANALYZE :sch.dim_patient;
ANALYZE :sch.dim_provider;
ANALYZE :sch.dim_specialty;
ANALYZE :sch.dim_department;
ANALYZE :sch.fact_encounter;
ANALYZE :sch.fact_diagnosis;
ANALYZE :sch.fact_procedure;
ANALYZE :sch.fact_billing;
ANALYZE :sch.dim_provider_department;
ANALYZE :sch.agg_specialty_month;
ANALYZE :sch.agg_specialty_month_revenue;
ANALYZE :sch.agg_diagnosis_procedure;
