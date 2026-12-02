#!/usr/bin/env bash
# Rebuild the reporting layer for one database and swap it in.
#
#   ./scripts/refresh.sh [database]
#
# Builds into reporting_build from read-only clinical queries, validates the
# result, then replaces reporting in a single transaction. A failed build or a
# failed check leaves the live layer exactly as it was.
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

psql_run() {
    docker compose exec -T db psql \
        -U "$POSTGRES_USER" \
        -d "$database" \
        -v ON_ERROR_STOP=1 \
        "$@"
}

{
    echo "== refresh ${database} started $(date -u +%FT%TZ)"

    psql_run -f /lab/sql/30_layer/00_role.sql
    psql_run -c "DROP SCHEMA IF EXISTS reporting_build CASCADE"
    psql_run -c "CREATE SCHEMA reporting_build"
    psql_run -v sch=reporting_build -f /lab/sql/30_layer/01_schema.sql
    psql_run -v sch=reporting_build -f /lab/sql/30_layer/02_load.sql

    validation="$(psql_run -tA -F'|' -v sch=reporting_build -f /lab/sql/30_layer/03_validate.sql)"
    echo "validation: ${validation}"

    if [ "${validation%%|*}" != "0" ]; then
        echo "validation failed: live layer left untouched"
        exit 1
    fi

    if ! ./scripts/healthcheck.sh "$database" reporting_build; then
        echo "health check failed: live layer left untouched"
        exit 1
    fi

    psql_run -f /lab/sql/30_layer/04_swap.sql
    echo "== refresh ${database} finished $(date -u +%FT%TZ)"
} 2>&1 | tee "$log"
