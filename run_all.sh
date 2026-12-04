#!/usr/bin/env bash
# Rebuild everything from a clean checkout.
#
#   ./run_all.sh             postgres, three databases, three layers, health checks
#   ./run_all.sh --measure   also re-time every report at both scales
#
# Safe to re-run. Databases are dropped and recreated from the CSVs; generated
# scaled data is reused when already present, and regenerated when not.
set -euo pipefail

cd "$(dirname "$0")"
set -a
. ./.env
set +a

# Git Bash rewrites absolute container paths such as /lab/M04_Resources.
export MSYS2_ARG_CONV_EXCL='*'

run_measurements=0
if [ "${1:-}" = "--measure" ]; then
    run_measurements=1
fi

admin() {
    docker compose exec -T db psql -U "$POSTGRES_USER" -d postgres -v ON_ERROR_STOP=1 "$@"
}

ensure_database() {
    local name="$1"
    if ! admin -tAc "SELECT 1 FROM pg_database WHERE datname = '${name}'" | grep -q 1; then
        admin -c "CREATE DATABASE ${name}" > /dev/null
    fi
}

load_given_extract() {
    docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 \
        -c "DROP SCHEMA IF EXISTS clinical CASCADE" > /dev/null
    docker compose exec -T -w /lab/M04_Resources db psql \
        -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -f schema.sql \
        > results/baseline/load_schema.log 2>&1
    docker compose exec -T -w /lab/M04_Resources db psql \
        -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -f load.sql \
        > results/baseline/load_data.log 2>&1
    tail -n 2 results/baseline/load_data.log
}

echo "== postgres"
docker compose up -d --wait

echo "== sample extract"
ensure_database "$POSTGRES_DB"
load_given_extract

for factor in 4 12; do
    echo "== scaled extract ${factor}x"
    if [ ! -f "scaled/factor_${factor}/data/encounters.csv" ]; then
        python scripts/scale_up.py --factor "$factor" --out "scaled/factor_${factor}"
    else
        echo "   reusing scaled/factor_${factor}/data"
    fi
    ./scripts/load_scaled.sh "$factor" | tail -n 1
done

for database in "$POSTGRES_DB" "healthtech_x4" "healthtech_x12"; do
    echo "== reporting layer: ${database}"
    # One-time role setup, repeated here because the load above recreated the
    # clinical tables and their grants.
    ./scripts/setup_roles.sh "$database" | sed 's/^/   /'
    # refresh.sh writes its own log under results/refresh/, so no redirect here.
    ./scripts/refresh.sh "$database" > /dev/null 2>&1 || {
        echo "   refresh failed, see results/refresh/${database}.log"
        exit 1
    }
    grep -E "^validation|Overall" "results/refresh/${database}.log" | sed 's/^/   /'
done

for scale in 4 12; do
    echo "== report outputs and plans: layer at ${scale}x"
    ./scripts/run_reports.sh sql/40_reports "healthtech_x${scale}" "results/layer/factor_${scale}" > /dev/null
    docker compose exec -T db psql -U "$POSTGRES_USER" -d "healthtech_x${scale}" \
        -f /lab/sql/60_figures/01_memo_figures.sql > "results/layer/factor_${scale}/memo_figures.out"
done

if [ "$run_measurements" -eq 1 ]; then
    for scale in 4 12; do
        echo "== measurements: source vs layer at ${scale}x"
        python scripts/measure.py --label "baseline_${scale}x" --database "healthtech_x${scale}" \
            --sql-dir sql/10_baseline --runs 5
        python scripts/measure.py --label "layer_${scale}x" --database "healthtech_x${scale}" \
            --sql-dir sql/40_reports --runs 5
        python scripts/measure.py --label "pairs_live_join_${scale}x" --database "healthtech_x${scale}" \
            --sql-dir sql/45_alternatives --runs 5
        ./scripts/run_reports.sh sql/45_alternatives "healthtech_x${scale}" \
            "results/alternatives/factor_${scale}" > /dev/null
    done
fi

echo "== done"
echo "   sample:     ${POSTGRES_DB}"
echo "   scaled:     healthtech_x4 (554,752 encounters), healthtech_x12 (1,664,256)"
echo "   health:     results/health/*.md"
echo "   reports:    results/layer/"
echo "   timings:    results/measurements/"
