-- Reconciles the reporting layer's money against the raw source. Every
-- difference is one of the two removals agreed in Phase 2: bills pointing at an
-- encounter that does not exist, and bills entered twice. Expected and actual
-- must agree to the cent.
\set ON_ERROR_STOP on

WITH numbered AS (
    SELECT
        b.billing_id,
        b.encounter_id,
        b.charge_amount,
        b.paid_amount,
        b.billed_at,
        row_number() OVER (
            PARTITION BY b.encounter_id, b.charge_amount, b.paid_amount, b.billed_at
            ORDER BY b.billing_id
        ) AS row_in_group
    FROM clinical.billing AS b
),
orphan_bills AS (
    SELECT
        coalesce(sum(b.charge_amount), 0) AS charge,
        coalesce(sum(b.paid_amount), 0) AS paid,
        count(*) AS rows
    FROM clinical.billing AS b
    LEFT JOIN clinical.encounters AS e ON e.encounter_id = b.encounter_id
    WHERE e.encounter_id IS NULL
),
duplicate_bills AS (
    SELECT
        coalesce(sum(charge_amount), 0) AS charge,
        coalesce(sum(paid_amount), 0) AS paid,
        count(*) AS rows
    FROM numbered
    WHERE row_in_group > 1
),
orphan_duplicates AS (
    SELECT
        coalesce(sum(n.charge_amount), 0) AS charge,
        coalesce(sum(n.paid_amount), 0) AS paid,
        count(*) AS rows
    FROM numbered AS n
    WHERE n.row_in_group > 1
      AND NOT EXISTS (SELECT 1 FROM clinical.encounters AS e WHERE e.encounter_id = n.encounter_id)
)
SELECT
    'raw source' AS item,
    (SELECT round(sum(charge_amount), 2) FROM clinical.billing) AS charge,
    (SELECT round(sum(paid_amount), 2) FROM clinical.billing) AS paid,
    (SELECT count(*) FROM clinical.billing) AS rows_removed
UNION ALL
SELECT
    'minus bills on missing encounters',
    -orphan_bills.charge,
    -orphan_bills.paid,
    orphan_bills.rows
FROM orphan_bills
UNION ALL
SELECT
    'minus duplicate bills on real encounters',
    -(duplicate_bills.charge - orphan_duplicates.charge),
    -(duplicate_bills.paid - orphan_duplicates.paid),
    duplicate_bills.rows - orphan_duplicates.rows
FROM duplicate_bills, orphan_duplicates
UNION ALL
SELECT
    'expected layer',
    (SELECT sum(charge_amount) FROM clinical.billing)
        - orphan_bills.charge
        - duplicate_bills.charge
        + orphan_duplicates.charge,
    (SELECT sum(paid_amount) FROM clinical.billing)
        - orphan_bills.paid
        - duplicate_bills.paid
        + orphan_duplicates.paid,
    0
FROM orphan_bills, duplicate_bills, orphan_duplicates
UNION ALL
SELECT
    'actual layer',
    (SELECT round(sum(charge_amount), 2) FROM reporting.fact_billing),
    (SELECT round(sum(paid_amount), 2) FROM reporting.fact_billing),
    0;
