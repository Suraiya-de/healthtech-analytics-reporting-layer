# ADR-006: Readmission means an unplanned inpatient or emergency return within 30 days

**Status:** Accepted (client decision, Phase 2)

## Context

The brief defines a readmission as a discharge followed by a new encounter for
the same patient within 30 days, and asks for the holes in that definition. The
literal version returns 33,226 of 138,123 discharges (24.1%), of which 22,185
(67%) are outpatient follow-ups, 2,247 start on the discharge day, and 1,648
follow a discharge already flagged `planned_readmission`.

## Decision

A discharge is counted as readmitted when the next encounter for the same patient
is an **inpatient or emergency** encounter starting **more than 0 and at most 30
days** after the discharge date, and the index discharge was not flagged
`planned_readmission`. Encounters with no discharge date cannot be index
admissions. The specialty credited is the one that discharged the patient.

The literal definition is reported beside it as a sensitivity line, so the
client can see what changes and why.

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
