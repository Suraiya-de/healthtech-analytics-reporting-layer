# ADR-004: How the layer refreshes, and what it pre-computes

**Status:** Accepted (client decision, Phase 3)

## Context

Two questions sit together because one dictates the cost of the other. The
reports must be pullable mid-meeting, the refresh must run on a documented
schedule, and a reader must never see half-loaded data. The extract has no
`updated_at` column anywhere, so there is no reliable way to see what changed
between loads.

Baseline evidence, against the source: at 555k encounters the four reports take
2.0–3.1 s warm; at 1.66M they take 4.1–9.7 s
(`results/measurements/baseline_4x.csv`, `baseline_12x.csv`). The budget is 2 s
per report at 1.66M.

## Decision 4a: refresh by building beside the live schema, then swapping

1. `CREATE SCHEMA reporting_build` and populate every table inside it, reading
   `clinical` only through `SELECT`.
2. In one transaction: `DROP SCHEMA reporting CASCADE`, `ALTER SCHEMA
   reporting_build RENAME TO reporting`, re-apply grants to `reporting_reader`.
3. If any step fails, the transaction rolls back and yesterday's layer stays
   live and complete.

### Alternatives for 4a

- **`TRUNCATE` and reinsert in one transaction.** Simpler script, but every table
  is locked for the whole load and readers either block or read nothing.
- **Incremental upsert with a watermark.** Cheapest at scale, but with no
  `updated_at` or reliable sequence on the source, a watermark would silently
  miss updates. It would look right and be wrong.
- **Rebuild into a new database and rename it.** Not possible across databases,
  and the brief keeps everything on existing infrastructure.

## Decision 4b: pre-compute the two monthly summaries and the readmission flag

Pre-computed at refresh:

- `agg_specialty_month`: specialty × month × visit type, encounters and distinct
  patients. Answers question 1.
- `agg_specialty_month_revenue`: specialty × month, billed encounters, charge,
  paid, written-off and outstanding. Answers question 4.
- `fact_encounter.is_readmission_30d`: the unplanned 30-day rule from ADR-006,
  computed once per discharge instead of a self-join per report.
- `fact_encounter.is_return_30d_literal`: the brief's literal wording, kept
  beside it as the sensitivity line ADR-006 promises.

Left live: question 2, a join over the two bridges, and question 3's detail
(specialty rates come from the flag).

### Alternatives for 4b

- **Indexes only, no summaries.** Q1 and Q4 would still need a full scan of the
  fact and its indexes per report; Q3 needs a patient-history self-join that ran
  8.2 s at 1.66M against the source. No headroom against a 2 s budget.
- **Pre-compute everything, including the top diagnosis-procedure pairs.** Fixes
  the top-N in the table, hides the Phase 2 warning, and multiplies refresh work
  for a report that is already the weakest signal in the data.

## Consequences

Good: readers see a complete layer or the previous one, never a partial one; Q1
and Q4 become small indexed lookups; the readmission self-join happens once per
refresh rather than once per meeting. Bad: two schemas and a swap step to
maintain, grants must be re-applied each time, and the summaries are only as
fresh as the last refresh.

## Cost if we are wrong

If the nightly rebuild outgrows its window at 12×, the summaries make it easy to
move to incremental refresh for the aggregates only. If a reader needs
between-refresh data, the layer is one night behind and must say so on the
report.

## What would make us revisit

Refresh duration approaching the maintenance window, or a source change that
provides reliable change timestamps.

## Amendment (Phase 4): question 2 joins the pre-computed set

Decision 4b left question 2 live. The live join, kept as
`sql/45_alternatives/02_pairs_live_join.sql`, measured 3,201.7 ms warm at 555k
encounters and 10,911.4 ms at 1.66M, 5.5 times the budget. The plan spills each
worker's sort to disk: 32 to 34 MB at 555k, about 100 MB at 1.66M
(`results/measurements/pairs_live_join_4x.csv`, `pairs_live_join_12x.csv`,
`results/alternatives/`).

The original argument against pre-computing pairs was that it would hide the
Phase 2 data warning and fix the top-N. Both points were wrong: the warning now
travels as a column in the report's output, and the top-N was already fixed at
25. `agg_diagnosis_procedure` is built at refresh and question 2 reads it, at
1.5 ms warm at 1.66M. Client decision, Phase 4.
