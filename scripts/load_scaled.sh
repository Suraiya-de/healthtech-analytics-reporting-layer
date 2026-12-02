#!/usr/bin/env bash
# Create the database for one scale factor and load the generated extract into
# it. The clinical schema comes from the provided schema.sql, unmodified.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

# Git Bash rewrites absolute container paths such as /lab/sql into Windows paths.
export MSYS2_ARG_CONV_EXCL='*'

factor="${1:?usage: load_scaled.sh <factor>}"
database="healthtech_x${factor}"
scaled_dir="/lab/scaled/factor_${factor}"
log_dir="results/load"
mkdir -p "${log_dir}"

admin() {
    docker compose exec -T db psql -U "$POSTGRES_USER" -d postgres -v ON_ERROR_STOP=1 "$@"
}

if ! admin -tAc "SELECT 1 FROM pg_database WHERE datname = '${database}'" | grep -q 1; then
    admin -c "CREATE DATABASE ${database}"
fi

docker compose exec -T -w /lab/M04_Resources db psql \
    -U "$POSTGRES_USER" -d "$database" -v ON_ERROR_STOP=1 -f schema.sql \
    > "${log_dir}/${database}_schema.log" 2>&1

docker compose exec -T db psql \
    -U "$POSTGRES_USER" -d "$database" -v ON_ERROR_STOP=1 \
    -v scaled_dir="$scaled_dir" -f /lab/sql/00_load_scaled.sql \
    > "${log_dir}/${database}_load.log" 2>&1

tail -n 14 "${log_dir}/${database}_load.log"
