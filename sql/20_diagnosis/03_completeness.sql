-- Missing values in every column that a report depends on.

SELECT
    'encounters' AS table_name,
    count(*) AS total_rows,
    count(*) FILTER (WHERE patient_id IS NULL) AS patient_id,
    count(*) FILTER (WHERE provider_id IS NULL) AS provider_id,
    count(*) FILTER (WHERE department_id IS NULL) AS department_id,
    count(*) FILTER (WHERE visit_type IS NULL) AS visit_type,
    count(*) FILTER (WHERE admission_date IS NULL) AS admission_date,
    count(*) FILTER (WHERE discharge_date IS NULL) AS discharge_date,
    count(*) FILTER (WHERE admission_source IS NULL) AS admission_source,
    count(*) FILTER (WHERE discharge_disposition IS NULL) AS discharge_disposition,
    count(*) FILTER (WHERE specialty_id IS NULL) AS specialty_id
FROM clinical.encounters;

SELECT
    'patients' AS table_name,
    count(*) AS total_rows,
    count(*) FILTER (WHERE first_name IS NULL) AS first_name,
    count(*) FILTER (WHERE last_name IS NULL) AS last_name,
    count(*) FILTER (WHERE date_of_birth IS NULL) AS date_of_birth,
    count(*) FILTER (WHERE sex IS NULL) AS sex,
    count(*) FILTER (WHERE city IS NULL) AS city,
    count(*) FILTER (WHERE region IS NULL) AS region,
    count(*) FILTER (WHERE registered_at IS NULL) AS registered_at
FROM clinical.patients;

SELECT
    'providers' AS table_name,
    count(*) AS total_rows,
    count(*) FILTER (WHERE full_name IS NULL) AS full_name,
    count(*) FILTER (WHERE specialty_id IS NULL) AS specialty_id,
    count(*) FILTER (WHERE department_id IS NULL) AS department_id,
    count(*) FILTER (WHERE npi IS NULL) AS npi,
    count(*) FILTER (WHERE active IS NULL) AS active,
    count(*) FILTER (WHERE hired_at IS NULL) AS hired_at
FROM clinical.providers;

SELECT
    'diagnoses' AS table_name,
    count(*) AS total_rows,
    count(*) FILTER (WHERE encounter_id IS NULL) AS encounter_id,
    count(*) FILTER (WHERE icd10_code IS NULL) AS icd10_code,
    count(*) FILTER (WHERE icd10_description IS NULL) AS icd10_description,
    count(*) FILTER (WHERE is_primary IS NULL) AS is_primary,
    count(*) FILTER (WHERE diagnosed_at IS NULL) AS diagnosed_at
FROM clinical.diagnoses;

SELECT
    'procedures' AS table_name,
    count(*) AS total_rows,
    count(*) FILTER (WHERE encounter_id IS NULL) AS encounter_id,
    count(*) FILTER (WHERE cpt_code IS NULL) AS cpt_code,
    count(*) FILTER (WHERE cpt_description IS NULL) AS cpt_description,
    count(*) FILTER (WHERE performed_at IS NULL) AS performed_at,
    count(*) FILTER (WHERE provider_id IS NULL) AS provider_id
FROM clinical.procedures;

SELECT
    'billing' AS table_name,
    count(*) AS total_rows,
    count(*) FILTER (WHERE encounter_id IS NULL) AS encounter_id,
    count(*) FILTER (WHERE charge_amount IS NULL) AS charge_amount,
    count(*) FILTER (WHERE payer_type IS NULL) AS payer_type,
    count(*) FILTER (WHERE billed_at IS NULL) AS billed_at,
    count(*) FILTER (WHERE paid_amount IS NULL) AS paid_amount,
    count(*) FILTER (WHERE payment_status IS NULL) AS payment_status
FROM clinical.billing;
