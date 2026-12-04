-- Replace the live layer with the freshly built one in a single transaction.
-- Readers see either the previous layer or the new one, never a partial build.
--
-- The reporting schema belongs entirely to the build. Every object in it is
-- created by 01_schema.sql and 02_load.sql, and the whole schema is dropped
-- here each night, so anything added to reporting by hand (a view, an index,
-- a grant) is lost at the next refresh. Add such objects to 01_schema.sql, and
-- grants to the block below, which re-applies them on every swap.
\set ON_ERROR_STOP on

BEGIN;

DROP SCHEMA IF EXISTS reporting CASCADE;
ALTER SCHEMA reporting_build RENAME TO reporting;

GRANT USAGE ON SCHEMA reporting TO reporting_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA reporting TO reporting_reader;

COMMIT;
