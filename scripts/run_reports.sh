#!/usr/bin/env bash
# Runs every query in one folder and saves each result plus its
# EXPLAIN (ANALYZE, BUFFERS) plan.
#
#   ./scripts/run_reports.sh <sql_dir> [database] [output_dir]
#
#   ./scripts/run_reports.sh sql/10_baseline healthtech_x4 results/scaled/factor_4
#   ./scripts/run_reports.sh sql/40_reports  healthtech_x4 results/layer/factor_4
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

sql_dir="${1:?usage: run_reports.sh <sql_dir> [database] [output_dir]}"
database="${2:-$POSTGRES_DB}"
out_dir="${3:-results/baseline}"
mkdir -p "$out_dir"

run_psql() {
    docker compose exec -T db psql \
        -U "$POSTGRES_USER" \
        -d "$database" \
        -v ON_ERROR_STOP=1 \
        "$@"
}

for query in "$sql_dir"/*.sql; do
    stem="$(basename "$query" .sql)"
    echo "== ${stem}"
    run_psql -c '\timing on' -f - < "$query" > "${out_dir}/${stem}.out"
    { printf 'EXPLAIN (ANALYZE, BUFFERS, COSTS true, SUMMARY true)\n'; cat "$query"; } \
        | run_psql -f - > "${out_dir}/${stem}.explain.txt"
done

echo "${database}: outputs in ${out_dir}/"
