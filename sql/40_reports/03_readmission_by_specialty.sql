-- Q3: 30-day readmission by specialty, using the rule in ADR-006, with the
-- brief's literal wording beside it as a sensitivity line. Both flags are
-- computed at refresh, so this query does not join the fact to itself.
SELECT
    s.specialty_name,
    count(*) FILTER (WHERE f.is_readmission_30d IS NOT NULL) AS eligible_discharges,
    count(*) FILTER (WHERE f.is_readmission_30d) AS readmissions_30d,
    round(
        100.0 * count(*) FILTER (WHERE f.is_readmission_30d)
        / nullif(count(*) FILTER (WHERE f.is_readmission_30d IS NOT NULL), 0),
        1
    ) AS readmission_rate_pct,
    count(*) AS closed_discharges,
    count(*) FILTER (WHERE f.is_return_30d_literal) AS literal_returns_30d,
    round(100.0 * count(*) FILTER (WHERE f.is_return_30d_literal) / count(*), 1) AS literal_rate_pct
FROM reporting.fact_encounter AS f
JOIN reporting.dim_specialty AS s ON s.specialty_key = f.specialty_key
WHERE f.is_return_30d_literal IS NOT NULL
GROUP BY
    s.specialty_name
ORDER BY
    readmission_rate_pct DESC,
    s.specialty_name;
