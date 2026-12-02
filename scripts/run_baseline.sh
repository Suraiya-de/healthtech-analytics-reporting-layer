#!/usr/bin/env bash
# Runs the four baseline queries against the untouched clinical schema and
# saves each result plus its EXPLAIN (ANALYZE, BUFFERS) plan.
#
#   ./scripts/run_baseline.sh [database] [output_dir]
#
# Defaults to the sample database and results/baseline/.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

database="${1:-$POSTGRES_DB}"
out_dir="${2:-results/baseline}"
mkdir -p "$out_dir"

run_psql() {
    docker compose exec -T db psql \
        -U "$POSTGRES_USER" \
        -d "$database" \
        -v ON_ERROR_STOP=1 \
        "$@"
}

for query in sql/10_baseline/*.sql; do
    stem="$(basename "$query" .sql)"
    echo "== ${stem}"
    run_psql -c '\timing on' -f - < "$query" > "${out_dir}/${stem}.out"
    { printf 'EXPLAIN (ANALYZE, BUFFERS, COSTS true, SUMMARY true)\n'; cat "$query"; } \
        | run_psql -f - > "${out_dir}/${stem}.explain.txt"
done

echo "${database}: outputs in ${out_dir}/"
