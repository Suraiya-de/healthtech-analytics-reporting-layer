# Diagrams

## Source system

Every relationship is logical only: the schema declares no foreign keys, so
nothing has prevented the orphaned references counted in
`results/diagnosis/02_orphaned_references.out`.

```mermaid
erDiagram
    SPECIALTIES ||--o{ PROVIDERS : "specialty_id (no FK)"
    SPECIALTIES ||--o{ ENCOUNTERS : "specialty_id (no FK)"
    DEPARTMENTS ||--o{ PROVIDERS : "department_id (no FK)"
    DEPARTMENTS ||--o{ ENCOUNTERS : "department_id (no FK)"
    PATIENTS ||--o{ ENCOUNTERS : "patient_id (no FK)"
    PROVIDERS ||--o{ ENCOUNTERS : "provider_id (no FK)"
    ENCOUNTERS ||--o{ DIAGNOSES : "encounter_id (no FK)"
    ENCOUNTERS ||--o{ PROCEDURES : "encounter_id (no FK)"
    ENCOUNTERS ||--o{ BILLING : "encounter_id (no FK)"
```

## Target reporting layer

One row per encounter in the centre; diagnoses, procedures and billing hang off
it at their own grain. Dates are keys into a date dimension, so month grouping
is a join rather than a function call over 1.6M rows.

```mermaid
erDiagram
    DIM_DATE ||--o{ FACT_ENCOUNTER : "admission_date_key"
    DIM_PATIENT ||--o{ FACT_ENCOUNTER : "patient_key"
    DIM_PROVIDER ||--o{ FACT_ENCOUNTER : "provider_key"
    DIM_SPECIALTY ||--o{ FACT_ENCOUNTER : "specialty_key"
    DIM_DEPARTMENT ||--o{ FACT_ENCOUNTER : "department_key"
    FACT_ENCOUNTER ||--o{ FACT_DIAGNOSIS : "encounter_key"
    FACT_ENCOUNTER ||--o{ FACT_PROCEDURE : "encounter_key"
    FACT_ENCOUNTER ||--o{ FACT_BILLING : "encounter_key"
```

## History and summaries

The provider department dimension carries its own periods, and the monthly
summaries are built at refresh rather than queried from the fact each time.
`agg_diagnosis_procedure` stands alone with no keys into the dimensions: it
holds counts by code pair, which is what question 2 reads.

```mermaid
erDiagram
    DIM_PROVIDER ||--o{ DIM_PROVIDER_DEPARTMENT : "provider_key"
    DIM_DEPARTMENT ||--o{ DIM_PROVIDER_DEPARTMENT : "department_key"
    DIM_SPECIALTY ||--o{ AGG_SPECIALTY_MONTH : "specialty_key"
    DIM_SPECIALTY ||--o{ AGG_SPECIALTY_MONTH_REVENUE : "specialty_key"
    DIM_DATE ||--o{ AGG_SPECIALTY_MONTH : "month_key"
    DIM_DATE ||--o{ AGG_SPECIALTY_MONTH_REVENUE : "month_key"
```

## Refresh

```mermaid
sequenceDiagram
    participant Job as refresh.sh
    participant C as clinical (read-only)
    participant B as reporting_build
    participant H as health checks
    participant R as reporting (live)
    Job->>C: SELECT dimensions and facts
    Job->>B: build tables, flags, summaries
    Job->>Job: validate row counts and rule totals
    alt validation passes
        Job->>H: 14 checks against the build
        alt no FAIL
            Job->>R: drop, rename build, re-grant, commit
        else any FAIL
            Job->>Job: keep yesterday's layer live
        end
    else validation fails
        Job->>Job: roll back, keep yesterday's layer
    end
```
