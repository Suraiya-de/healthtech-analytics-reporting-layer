#!/usr/bin/env bash
# One-time setup for one database: creates the reporting roles and grants the
# refresh role read access to clinical (sql/30_layer/00_role.sql).
#
#   ./scripts/setup_roles.sh [database]
#
# Run after the clinical data is loaded, and again after it is reloaded, because
# reloading recreates the clinical tables and their grants with them.
# run_all.sh and verify_rebuild.sh call it; refresh.sh refuses to run without it.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

# Git Bash rewrites absolute container paths such as /lab/sql.
export MSYS2_ARG_CONV_EXCL='*'

database="${1:-$POSTGRES_DB}"

docker compose exec -T db psql \
    -U "$POSTGRES_USER" \
    -d "$database" \
    -v ON_ERROR_STOP=1 \
    -q \
    -f /lab/sql/30_layer/00_role.sql

echo "${database}: reporting_builder and reporting_reader ready"
