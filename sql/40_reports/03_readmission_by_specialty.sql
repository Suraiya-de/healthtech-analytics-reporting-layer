-- Q3: 30-day readmission by specialty, using the rule in ADR-006, with the
-- brief's literal wording beside it as a sensitivity line. Both flags are
-- computed at refresh (sql/30_layer/02_load.sql), so this query does not join
-- the fact to itself.
--
-- Populations, both set at refresh and checked by sql/30_layer/03_validate.sql:
--   is_return_30d_literal is non-NULL on every closed discharge (a discharge
--     date is present) of a known patient. NULL means an open stay, or an
--     encounter whose patient is missing from the source (key -1). The WHERE
--     clause keeps exactly that population.
--   is_readmission_30d is non-NULL on the same rows minus planned
--     readmissions, so the ADR-006 denominator is a subset of the literal one.
SELECT
    s.specialty_name,
    count(*) FILTER (WHERE f.is_readmission_30d IS NOT NULL) AS eligible_discharges,
    count(*) FILTER (WHERE f.is_readmission_30d) AS readmissions_30d,
    round(
        100.0 * count(*) FILTER (WHERE f.is_readmission_30d)
        / nullif(count(*) FILTER (WHERE f.is_readmission_30d IS NOT NULL), 0),
        1
    ) AS readmission_rate_pct,
    count(*) AS literal_eligible_discharges,
    count(*) FILTER (WHERE f.is_return_30d_literal) AS literal_returns_30d,
    round(
        100.0 * count(*) FILTER (WHERE f.is_return_30d_literal)
        / nullif(count(*), 0),
        1
    ) AS literal_rate_pct
FROM reporting.fact_encounter AS f
JOIN reporting.dim_specialty AS s ON s.specialty_key = f.specialty_key
WHERE f.is_return_30d_literal IS NOT NULL
GROUP BY
    s.specialty_name
ORDER BY
    readmission_rate_pct DESC,
    s.specialty_name;
