-- One-time provisioning for one database, run by scripts/setup_roles.sh after
-- the clinical data is loaded. It is not part of the nightly refresh. Roles
-- belong to the whole PostgreSQL instance; the grants below are per database,
-- so the script runs once for each database that gets a layer.
--
-- reporting_builder  what the refresh runs as. Reads clinical, owns
--                    reporting_build and reporting, and has no write
--                    privilege on clinical.
-- reporting_reader   the only role analysts get. Reads reporting and nothing
--                    in clinical.
--
-- Both are NOLOGIN group roles, so no password lives in this repository. A
-- person or a scheduler gets a login role of their own and is made a member,
-- with the password set from the team's secrets store, never from a file here:
--
--     CREATE ROLE analyst_name LOGIN;          -- then \password analyst_name
--     GRANT reporting_reader TO analyst_name;
--
--     CREATE ROLE refresh_job LOGIN;           -- the nightly scheduler
--     GRANT reporting_builder TO refresh_job;
--
-- In this lab the container has one admin login, so refresh.sh connects as that
-- login and switches to reporting_builder for the whole session.
\set ON_ERROR_STOP on

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'reporting_reader') THEN
        CREATE ROLE reporting_reader NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'reporting_builder') THEN
        CREATE ROLE reporting_builder NOLOGIN;
    END IF;
END
$$;

GRANT CONNECT ON DATABASE :"DBNAME" TO reporting_reader, reporting_builder;
GRANT CREATE ON DATABASE :"DBNAME" TO reporting_builder;
GRANT USAGE ON SCHEMA clinical TO reporting_builder;
GRANT SELECT ON ALL TABLES IN SCHEMA clinical TO reporting_builder;

-- A layer built before the builder role existed belongs to the admin login.
-- Hand both schemas over so the builder can replace them.
DO $$
DECLARE
    schema_name text;
BEGIN
    FOREACH schema_name IN ARRAY ARRAY['reporting', 'reporting_build'] LOOP
        IF EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = schema_name) THEN
            EXECUTE format('ALTER SCHEMA %I OWNER TO reporting_builder', schema_name);
        END IF;
    END LOOP;
END
$$;
