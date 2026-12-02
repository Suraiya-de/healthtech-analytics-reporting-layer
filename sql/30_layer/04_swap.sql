-- Replace the live layer with the freshly built one in a single transaction.
-- Readers see either the previous layer or the new one, never a partial build.
\set ON_ERROR_STOP on

BEGIN;

DROP SCHEMA IF EXISTS reporting CASCADE;
ALTER SCHEMA reporting_build RENAME TO reporting;

GRANT USAGE ON SCHEMA reporting TO reporting_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA reporting TO reporting_reader;

COMMIT;
