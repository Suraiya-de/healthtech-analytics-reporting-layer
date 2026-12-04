#!/usr/bin/env bash
# Shows the refresh gate refusing a broken build.
#
#   ./scripts/demo_gate.sh [database]
#
# Copies the live layer into reporting_build, adds one bill that breaks the
# charge = paid + written off + outstanding rule, and runs the same health
# check refresh.sh runs before its swap. The check must exit 1 and the live
# layer must be unchanged afterwards. Output goes to results/health/.
set -euo pipefail

cd "$(dirname "$0")/.."
set -a
. ./.env
set +a

export MSYS2_ARG_CONV_EXCL='*'

database="${1:-$POSTGRES_DB}"
out="results/health/gate_demo_${database}.txt"

# Runs as reporting_builder, the role a real refresh uses, so the copied build
# has the same owner as one refresh.sh would make.
psql_run() {
    docker compose exec -T -e PGOPTIONS="-c role=reporting_builder" db psql         -U "$POSTGRES_USER" -d "$database" -v ON_ERROR_STOP=1 "$@"
}

live_build_time() {
    psql_run -tAc "SELECT refreshed_at FROM reporting.refresh_metadata"
}

{
    before="$(live_build_time)"
    echo "live layer built at: ${before}"

    psql_run -q <<'SQL'
DROP SCHEMA IF EXISTS reporting_build CASCADE;
CREATE SCHEMA reporting_build;
DO $$
DECLARE
    table_name text;
BEGIN
    FOR table_name IN
        SELECT tablename FROM pg_tables WHERE schemaname = 'reporting'
    LOOP
        EXECUTE format('CREATE TABLE reporting_build.%I AS TABLE reporting.%I', table_name, table_name);
    END LOOP;
END
$$;
INSERT INTO reporting_build.fact_billing (
    billing_key, encounter_key, charge_amount, paid_amount,
    written_off_amount, outstanding_amount, payer_type, payment_status, billed_date_key
)
SELECT
    (SELECT max(billing_key) FROM reporting_build.fact_billing) + 1,
    f.encounter_key,
    100.00,
    0.00,
    0.00,
    0.00,
    'self_pay',
    'outstanding',
    20260101
FROM reporting_build.fact_encounter AS f
WHERE NOT EXISTS (
    SELECT 1 FROM reporting_build.fact_billing AS b WHERE b.encounter_key = f.encounter_key
)
LIMIT 1;
SQL
    echo "build copied, one broken bill injected"

    # The same call refresh.sh makes before it swaps.
    if ./scripts/healthcheck.sh "$database" reporting_build > /dev/null; then
        gate=0
    else
        gate=$?
    fi
    grep -E "FAIL|Overall" "results/health/${database}.md"
    echo "health check exit code: ${gate}"

    psql_run -q -c "DROP SCHEMA reporting_build CASCADE"
    after="$(live_build_time)"
    echo "live layer built at: ${after}"

    if [ "$gate" -ne 0 ] && [ "$before" = "$after" ]; then
        echo "RESULT: gate refused the build; live layer unchanged"
    else
        echo "RESULT: gate did not behave as expected"
        exit 1
    fi
} 2>&1 | tee "$out"

# Put the page for the live layer back.
./scripts/healthcheck.sh "$database" > /dev/null
