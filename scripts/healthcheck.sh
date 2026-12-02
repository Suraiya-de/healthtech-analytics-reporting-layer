#!/usr/bin/env bash
# Runs the data health checks and writes a one-page status.
#
#   ./scripts/healthcheck.sh [database] [schema]
#
# Defaults to the sample database and the live `reporting` schema. Exits 1 when
# any check fails, which is what stops a bad build from being published.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

export MSYS2_ARG_CONV_EXCL='*'

database="${1:-$POSTGRES_DB}"
schema_name="${2:-reporting}"
out_dir="results/health"
mkdir -p "$out_dir"
tsv="${out_dir}/${database}.tsv"
page="${out_dir}/${database}.md"

docker compose exec -T db psql \
    -U "$POSTGRES_USER" \
    -d "$database" \
    -v ON_ERROR_STOP=1 \
    -v sch="$schema_name" \
    -tA -F'|' \
    -f /lab/sql/50_health/01_health_checks.sql > "$tsv"

count_status() {
    awk -F'|' -v want="$1" '$5 == want { n++ } END { print n + 0 }' "$tsv"
}

passed="$(count_status PASS)"
warned="$(count_status WARN)"
failed="$(count_status FAIL)"
informed="$(count_status INFO)"

if [ "$failed" -gt 0 ]; then
    overall="FAIL"
elif [ "$warned" -gt 0 ]; then
    overall="WARN"
else
    overall="PASS"
fi

{
    echo "# Data health: ${database}"
    echo
    echo "Checked at $(date -u +%FT%TZ) against schema \`${schema_name}\`."
    if [ "$schema_name" = "reporting" ]; then
        echo "This is the live layer."
    else
        echo "This is the build that becomes live when the refresh commits."
    fi
    echo
    echo "| Check | Category | Value | Status | Note |"
    echo "|---|---|---|---|---|"
    awk -F'|' '{
        printf "| %s | %s | %s %s | %s | %s |\n", $1, $2, $3, $4, $5, $6
    }' "$tsv"
    echo
    echo "**Overall: ${overall}** — ${passed} pass, ${warned} warn, ${failed} fail, ${informed} info."
} > "$page"

cat "$page"

if [ "$failed" -gt 0 ]; then
    exit 1
fi
