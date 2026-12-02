# ADR-003: Diagnoses and procedures stay in bridge tables

**Status:** Accepted (client decision, Phase 0)

## Context

An encounter carries many diagnoses (255,612 across 138,688 encounters) and many
procedures (126,377). Question 2 asks which diagnosis and procedure combinations
occur together network-wide, which is a join across the two sets.

## Decision

Two tables keyed by encounter: `fact_diagnosis` at (encounter, ICD-10 code) and
`fact_procedure` at (encounter, CPT code). Pairs are produced by joining them on
the encounter key at query time, and the report carries the warning agreed in
Phase 2 that the pairing has no clinical signal in this extract.

## Alternatives considered

- **A precomputed pair table.** Materialises roughly 237,000 encounter pairs into
  a wider table that must be rebuilt whenever either side changes. It also hides
  that the pairs are an artefact of unrelated assignment, and fixes the top-N
  that the report can show.
- **Arrays on the encounter row.** Avoids two joins but makes pair counting a
  self-join over unnested arrays, which is slower and cannot use a normal index.
- **String concatenation of codes.** Cheapest to load and impossible to filter or
  count correctly.

## Consequences

Good: each code set can be filtered independently, a diagnosis with no procedure
still exists, and adding a code type later does not change the encounter grain.
Bad: question 2 costs a join of 255k against 126k rows, which took 2.8 s at 555k
encounters and 10.4 s at 1.66M in the baseline. The reporting layer needs
indexes on `encounter_key` in both bridges to get under budget.

## Cost if we are wrong

If pair reporting turns out to be the dominant workload, a summary table of
counted pairs can be added beside the bridges without touching them.

## What would make us revisit

A source fix that makes procedure-diagnosis linkage clinically meaningful, at
which point a precomputed pair summary becomes worth the refresh cost.
