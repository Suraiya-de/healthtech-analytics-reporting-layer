#!/usr/bin/env bash
# Proves the layer can be rebuilt from nothing: loads the 4x extract into a new
# database, refreshes it, and compares all four reports with healthtech_x4.
#
#   ./scripts/verify_rebuild.sh
#
# Writes results/refresh/rebuild_check.txt and exits 1 on any difference.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

export MSYS2_ARG_CONV_EXCL='*'

fresh="healthtech_rebuild"
reference="healthtech_x4"
out="results/refresh/rebuild_check.txt"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

admin() {
    docker compose exec -T db psql -U "$POSTGRES_USER" -d postgres -v ON_ERROR_STOP=1 "$@"
}

report() {
    docker compose exec -T db psql -U "$POSTGRES_USER" -d "$1" -v ON_ERROR_STOP=1 -f - < "$2"
}

{
    echo "== rebuild check started $(date -u +%FT%TZ)"
    admin -q -c "DROP DATABASE IF EXISTS ${fresh}"
    admin -q -c "CREATE DATABASE ${fresh}"

    docker compose exec -T -w /lab/M04_Resources db psql \
        -U "$POSTGRES_USER" -d "$fresh" -v ON_ERROR_STOP=1 -q -f schema.sql
    docker compose exec -T db psql \
        -U "$POSTGRES_USER" -d "$fresh" -v ON_ERROR_STOP=1 \
        -v scaled_dir=/lab/scaled/factor_4 -f /lab/sql/00_load_scaled.sql \
        | grep -E "^ (encounters|billing) "

    ./scripts/setup_roles.sh "$fresh" > /dev/null
    ./scripts/refresh.sh "$fresh" > /dev/null
    grep "^validation" "results/refresh/${fresh}.log"

    differences=0
    for query in sql/40_reports/*.sql; do
        stem="$(basename "$query" .sql)"
        report "$reference" "$query" > "${work}/${stem}.reference"
        report "$fresh" "$query" > "${work}/${stem}.fresh"
        if cmp -s "${work}/${stem}.reference" "${work}/${stem}.fresh"; then
            echo "${stem}: identical ($(wc -l < "${work}/${stem}.fresh") lines)"
        else
            echo "${stem}: DIFFERENT"
            differences=$((differences + 1))
        fi
    done

    admin -q -c "DROP DATABASE ${fresh}"
    echo "== rebuild check finished $(date -u +%FT%TZ), ${differences} report(s) differ"
    [ "$differences" -eq 0 ]
} 2>&1 | tee "$out"
