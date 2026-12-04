-- Demonstrates that the monitor catches a broken rule. A bill is inserted that
-- breaks the charge = paid + written off + outstanding identity, the checks are
-- run with it present, and the whole transaction is rolled back, so the live
-- layer is unchanged.
--
--   psql -v sch=reporting -f 02_injected_fault_demo.sql
\set ON_ERROR_STOP on

BEGIN;

INSERT INTO :sch.fact_billing (
    billing_key, encounter_key, charge_amount, paid_amount,
    written_off_amount, outstanding_amount, payer_type, payment_status, billed_date_key
)
SELECT
    (SELECT max(billing_key) FROM :sch.fact_billing) + 1,
    unbilled.encounter_key,
    100.00,
    0.00,
    0.00,
    0.00,
    'self_pay',
    'outstanding',
    20260101
FROM (
    SELECT f.encounter_key
    FROM :sch.fact_encounter AS f
    WHERE NOT EXISTS (
        SELECT 1 FROM :sch.fact_billing AS b WHERE b.encounter_key = f.encounter_key
    )
    LIMIT 1
) AS unbilled;

\echo 'checks with one injected fault:'
-- \ir resolves next to this file, so the demo does not depend on where the
-- sql folder is mounted.
\ir 01_health_checks.sql

ROLLBACK;
