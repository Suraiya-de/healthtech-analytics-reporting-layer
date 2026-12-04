#!/usr/bin/env bash
# Rebuild the reporting layer for one database and swap it in.
#
#   ./scripts/refresh.sh [database]
#
# Builds into reporting_build from read-only clinical queries, validates the
# result, runs the health gate, then replaces reporting in a single
# transaction. A failed build or a failed check leaves the live layer exactly
# as it was. Roles are provisioned once by scripts/setup_roles.sh, not here.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

# Git Bash rewrites absolute container paths such as /lab/sql.
export MSYS2_ARG_CONV_EXCL='*'

database="${1:-$POSTGRES_DB}"
log_dir="results/refresh"
mkdir -p "$log_dir"
log="${log_dir}/${database}.log"

# Every build and swap statement runs as reporting_builder, which can read
# clinical but not write it. The container has one admin login, so the session
# switches role at connection time.
psql_build() {
    docker compose exec -T -e PGOPTIONS="-c role=reporting_builder" db psql \
        -U "$POSTGRES_USER" \
        -d "$database" \
        -v ON_ERROR_STOP=1 \
        "$@"
}

{
    echo "== refresh ${database} started $(date -u +%FT%TZ)"

    roles_ready="$(docker compose exec -T db psql -U "$POSTGRES_USER" -d "$database" -tA -c "
        SELECT CASE
            WHEN to_regrole('reporting_builder') IS NULL
              OR to_regrole('reporting_reader') IS NULL THEN 'no'
            WHEN has_database_privilege('reporting_builder', current_database(), 'CREATE')
             AND has_table_privilege('reporting_builder', 'clinical.encounters', 'SELECT')
             AND coalesce((SELECT nspowner = to_regrole('reporting_builder')
                           FROM pg_namespace WHERE nspname = 'reporting'), true)
            THEN 'yes'
            ELSE 'no'
        END")"
    if [ "$roles_ready" != "yes" ]; then
        echo "roles not set up for ${database}: run ./scripts/setup_roles.sh ${database}"
        exit 1
    fi
    echo "running as: $(psql_build -tAc 'SELECT current_user')"

    # reporting_build is scratch space. Nothing reads it, and the live schema is
    # not touched until 04_swap.sql, so a crash anywhere before the swap costs
    # only a re-run: the next refresh drops whatever was left and starts again.
    psql_build -c "DROP SCHEMA IF EXISTS reporting_build CASCADE"
    psql_build -c "CREATE SCHEMA reporting_build"
    psql_build -v sch=reporting_build -f /lab/sql/30_layer/01_schema.sql
    psql_build -v sch=reporting_build -f /lab/sql/30_layer/02_load.sql

    # 03_validate.sql returns exactly one row: failed_checks|detail. Anything
    # else (no row, extra lines, a non-number) is treated as a failure, so a
    # malformed result can never read as success.
    validation="$(psql_build -tA -F'|' -v sch=reporting_build -f /lab/sql/30_layer/03_validate.sql)"
    echo "validation: ${validation}"

    if [ "$(printf '%s\n' "$validation" | wc -l)" -ne 1 ] \
        || ! [[ "$validation" =~ ^[0-9]+\| ]]; then
        echo "validation output not in the expected shape: live layer left untouched"
        exit 1
    fi
    if [ "${validation%%|*}" != "0" ]; then
        echo "validation failed: live layer left untouched"
        exit 1
    fi

    if ! ./scripts/healthcheck.sh "$database" reporting_build; then
        echo "health check failed: live layer left untouched"
        exit 1
    fi

    psql_build -f /lab/sql/30_layer/04_swap.sql

    # Evidence that the roles hold after every swap: expected f|f|t.
    echo "privileges (builder writes clinical | reader reads clinical | reader reads reporting): $(
        psql_build -tAc "SELECT
            has_table_privilege('reporting_builder', 'clinical.encounters', 'INSERT'),
            has_table_privilege('reporting_reader', 'clinical.encounters', 'SELECT'),
            has_table_privilege('reporting_reader', 'reporting.fact_encounter', 'SELECT')"
    )"
    echo "== refresh ${database} finished $(date -u +%FT%TZ)"
} 2>&1 | tee "$log"
