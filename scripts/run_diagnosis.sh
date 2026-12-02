#!/usr/bin/env bash
# Runs every diagnosis query against one database and saves the raw output.
#
#   ./scripts/run_diagnosis.sh [database] [output_dir]
#
# Defaults to the sample database and results/diagnosis/.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

database="${1:-$POSTGRES_DB}"
out_dir="${2:-results/diagnosis}"
mkdir -p "$out_dir"

for query in sql/20_diagnosis/*.sql; do
    stem="$(basename "$query" .sql)"
    echo "== ${stem}"
    docker compose exec -T db psql \
        -U "$POSTGRES_USER" \
        -d "$database" \
        -v ON_ERROR_STOP=1 \
        -c '\timing on' \
        -f - < "$query" > "${out_dir}/${stem}.out"
done

echo "${database}: outputs in ${out_dir}/"
