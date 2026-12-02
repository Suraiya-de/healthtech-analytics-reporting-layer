# ADR-006: Readmission means an unplanned inpatient or emergency return within 30 days

**Status:** Accepted (client decision, Phase 2)

## Context

The brief defines a readmission as a discharge followed by a new encounter for
the same patient within 30 days, and asks for the holes in that definition. The
literal version returns 33,226 of 138,123 discharges (24.1%). Of those, 22,185
(67%) are outpatient follow-ups and 1,648 follow a discharge already flagged
`planned_readmission`. A further 2,247 visits start on a discharge day, and the
literal wording does not say whether they count
(`results/diagnosis/08_consistency.out`).

## Decision

A discharge is counted as readmitted when the patient's first **inpatient or
emergency** encounter after it starts **more than 0 and at most 30 days** after
the discharge date. Outpatient visits in between do not stop the count. The
index discharge must not be flagged `planned_readmission`. The specialty
credited is the one that discharged the patient.

Not eligible, so the flag stays empty rather than "no":

- encounters with no discharge date, which cannot be index admissions;
- discharges flagged `planned_readmission`;
- encounters whose patient is missing from the source. They all share the
  "unknown" patient key, and matching on it would let unrelated people readmit
  each other.

An encounter never counts as its own return, which matters for the rows that end
before they start (finding 7).

The literal definition is computed at the same refresh as
`fact_encounter.is_return_30d_literal`: any later visit of any type, 1 to 30
days after any closed discharge. `sql/40_reports/03_readmission_by_specialty.sql`
shows both rates side by side, so the client can see what changes and why.

## Alternatives considered

- **The literal wording, all visit types.** Matches the brief sentence and the
  board's current mental model, but measures follow-up attendance, not
  readmission, and would overstate penalty exposure.
- **Inpatient only, no other exclusions.** Simple and conservative, but counts
  elective planned admissions as failures.
- **Any return within 30 days, excluding only planned.** Still counts outpatient
  follow-ups, which are the majority of returns.

## Consequences

Good: the rate measures a return to acute care, and the exclusions are visible
and reviewable. Bad: some genuine readmissions treated as outpatients are
excluded, and the number will look much lower than the 24% the literal
definition produces, which needs explaining to the board.

## Cost if we are wrong

If the client's payer or regulator uses the literal definition, the sensitivity
line already holds it and only the headline changes.

## What would make us revisit

A contractual or regulatory definition from the payer, or a source field that
marks planned versus unplanned admissions directly.
