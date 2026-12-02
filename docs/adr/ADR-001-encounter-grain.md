# ADR-001: One row of the central table is one encounter

**Status:** Accepted (client decision, Phase 0)

## Context

Four reports read the same events from different angles: visit volume, diagnosis
and procedure pairs, readmissions, and revenue. The source keeps encounters,
diagnoses, procedures and bills in separate tables with no foreign keys. A
reporting layer has to pick one grain for its central table, and every other
measure either fits that grain or needs its own table.

## Decision

`fact_encounter` holds one row per `encounter_id`, with one row per admission
that actually happened. Diagnoses and procedures live in their own tables keyed
by encounter, because one encounter carries 1.8 diagnoses and 0.9 procedures on
average and forcing them into the encounter row would either duplicate the
encounter or flatten the codes into unqueryable text.

`fact_billing` is also one row per encounter. Duplicate bills are removed first,
then the remaining bills for a visit are summed into charge, paid, written off
and outstanding. Payer and status keep one value per visit (the highest
alphabetically); status is not trusted anyway (finding 3), and no report groups
by payer.

## Alternatives considered

- **One row per encounter-diagnosis pair.** Makes diagnosis reporting trivial but
  duplicates encounter measures once per diagnosis, so visit counts become wrong
  unless every count uses `DISTINCT`. It also loses encounters with no diagnosis
  and cannot represent procedures without a third dimension.
- **One row per patient per month.** Would suit the monthly reports directly but
  destroys readmission logic, which needs each admission separately.
- **One wide row per encounter with diagnosis arrays.** Compact, but array
  filtering is slow, cannot be indexed like a join key, and makes "pairs" a
  string-matching exercise.

## Consequences

Good: visit volume, length of stay, readmission and revenue all read one table
at one grain, so counts agree between reports. Bad: every report that needs
diagnoses or procedures joins a bridge, and a careless join multiplies rows.

## Cost if we are wrong

If the client later needs line-item billing or claim-level reporting, a second
fact table is added and revenue moves there. Nothing else changes.

## What would make us revisit

A requirement to report at claim or service-line grain, or a source change that
gives encounters a stable visit identifier spanning departments.
