-- Reporting layer objects. Built in the schema named by :sch so the refresh
-- can construct a complete copy beside the live one and swap it in.
--
-- Keys are the source natural ids rather than generated surrogates: the layer
-- is rebuilt from scratch each night, and a natural key keeps every join
-- auditable back to the clinical row. The -1 member absorbs orphans and
-- missing departments instead of dropping the encounter.
\set ON_ERROR_STOP on

CREATE TABLE :sch.dim_date (
    date_key      integer PRIMARY KEY,
    full_date     date NOT NULL,
    year          integer NOT NULL,
    month         integer NOT NULL,
    month_start   date NOT NULL,
    month_key     integer NOT NULL,
    quarter       integer NOT NULL,
    day_name      text NOT NULL
);

CREATE TABLE :sch.dim_specialty (
    specialty_key  integer PRIMARY KEY,
    specialty_name text NOT NULL
);

CREATE TABLE :sch.dim_department (
    department_key  integer PRIMARY KEY,
    department_name text NOT NULL,
    hospital_id     integer,
    hospital_name   text
);

CREATE TABLE :sch.dim_patient (
    patient_key  integer PRIMARY KEY,
    patient_id   integer,
    sex          char(1) NOT NULL,
    birth_date   date,
    city         text,
    region       text,
    registered_at date
);

CREATE TABLE :sch.dim_provider (
    provider_key integer PRIMARY KEY,
    provider_id  integer,
    full_name    text,
    specialty_key integer NOT NULL,
    active       boolean,
    hired_at     date
);

CREATE TABLE :sch.fact_encounter (
    encounter_key        integer PRIMARY KEY,
    encounter_id         integer NOT NULL,
    patient_key          integer NOT NULL,
    provider_key         integer NOT NULL,
    department_key       integer NOT NULL,
    specialty_key        integer NOT NULL,
    admission_date_key   integer NOT NULL,
    discharge_date_key   integer,
    visit_type           text,
    admission_source     text,
    discharge_disposition text,
    length_of_stay_days  integer,
    is_open              boolean NOT NULL,
    is_readmission_30d   boolean,
    is_return_30d_literal boolean
);

CREATE TABLE :sch.fact_diagnosis (
    diagnosis_key     integer PRIMARY KEY,
    encounter_key     integer NOT NULL,
    icd10_code        text,
    icd10_description text,
    is_primary        boolean,
    diagnosed_date_key integer
);

CREATE TABLE :sch.fact_procedure (
    procedure_key      integer PRIMARY KEY,
    encounter_key      integer NOT NULL,
    cpt_code           text,
    cpt_description    text,
    performed_date_key integer,
    provider_key       integer NOT NULL
);

CREATE TABLE :sch.fact_billing (
    billing_key        integer PRIMARY KEY,
    encounter_key      integer NOT NULL UNIQUE,
    charge_amount      numeric(12,2),
    paid_amount        numeric(12,2),
    written_off_amount numeric(12,2),
    outstanding_amount numeric(12,2),
    payer_type         text,
    payment_status     text,
    billed_date_key    integer
);

CREATE TABLE :sch.dim_provider_department (
    provider_key   integer NOT NULL,
    department_key integer NOT NULL,
    valid_from     date NOT NULL,
    valid_to       date NOT NULL,
    source         text NOT NULL,
    confidence     text NOT NULL,
    PRIMARY KEY (provider_key, valid_from)
);

CREATE TABLE :sch.agg_specialty_month (
    month_key    integer NOT NULL,
    specialty_key integer NOT NULL,
    visit_type   text,
    encounters   bigint NOT NULL,
    patients     bigint NOT NULL,
    PRIMARY KEY (month_key, specialty_key, visit_type)
);

CREATE TABLE :sch.agg_specialty_month_revenue (
    month_key          integer NOT NULL,
    specialty_key      integer NOT NULL,
    billed_encounters  bigint NOT NULL,
    charge_amount      numeric(14,2) NOT NULL,
    paid_amount        numeric(14,2) NOT NULL,
    written_off_amount numeric(14,2) NOT NULL,
    outstanding_amount numeric(14,2) NOT NULL,
    PRIMARY KEY (month_key, specialty_key)
);

CREATE TABLE :sch.agg_diagnosis_procedure (
    icd10_code        text NOT NULL,
    cpt_code          text NOT NULL,
    icd10_description text,
    cpt_description   text,
    encounters        bigint NOT NULL,
    PRIMARY KEY (icd10_code, cpt_code)
);

CREATE TABLE :sch.refresh_metadata (
    refreshed_at    timestamptz NOT NULL,
    source_database text NOT NULL,
    encounters      bigint NOT NULL,
    patients        bigint NOT NULL
);

-- Serves the "next visit after this discharge" lookups in the readmission flags.
CREATE INDEX fact_encounter_patient_admission_idx ON :sch.fact_encounter (patient_key, admission_date_key);
CREATE INDEX fact_encounter_specialty_idx ON :sch.fact_encounter (specialty_key);
CREATE INDEX fact_encounter_admission_idx ON :sch.fact_encounter (admission_date_key);
CREATE INDEX fact_encounter_discharge_idx ON :sch.fact_encounter (discharge_date_key);
CREATE INDEX fact_diagnosis_encounter_idx ON :sch.fact_diagnosis (encounter_key);
CREATE INDEX fact_diagnosis_code_idx ON :sch.fact_diagnosis (icd10_code);
CREATE INDEX fact_procedure_encounter_idx ON :sch.fact_procedure (encounter_key);
CREATE INDEX fact_procedure_code_idx ON :sch.fact_procedure (cpt_code);
CREATE INDEX fact_billing_billed_idx ON :sch.fact_billing (billed_date_key);
