# ADR-005: Provider department history from encounter observations

**Status:** Accepted (client decision, Phase 3)

## Context

Compliance requires that reports about the past show where a provider was at the
time, and that history is tracked from now on. The source stores only each
provider's current department on `providers.department_id`. The only other
evidence is `encounters.department_id`, which exists for 14 of 24 months (from
2025-07) and is absent from 41.4% of encounters.

## Decision

A slowly changing dimension, `dim_provider_department`, with one row per
provider × department × period: `provider_key`, `department_key`, `valid_from`,
`valid_to`, `source` (`encounter_observed` or `unknown`), and a `confidence`
label. Periods are derived from the first and last encounter observed in each
department; gaps become `unknown` rather than being filled. Reports that need a
provider's department at a point in time join on the period containing the date
and show `unknown` when no observation exists.

## Recoverability statement

- **Coverage:** department is observed on 58% of the extract window (14 of 24
  months, July 2025 onward) and 58.6% of encounters.
- **Before July 2025:** nothing was recorded. Provider department for that
  period is permanently lost, not estimated.
- **Confidence:** medium. The encounter's department is where the work happened.
  A provider who covered another department, or whose work was recorded under a
  ward they do not belong to, will be assigned to that ward. There is no
  independent check in the extract.
- **From now on:** recording continues through the same encounter column, so the
  same medium confidence applies until the source records provider assignments
  directly.

## Alternatives considered

- **Back-date the current department to the start of the extract.** Gives every
  report a department and is exactly what compliance flagged: it invents history
  and would be indefensible in a review.
- **Current department only, no history.** Fails the requirement outright.
- **Infer history from encounter mix per provider per month.** Another layer of
  inference on top of medium-confidence evidence, with no way to validate it.

## Consequences

Good: history exists from the day the layer goes live, every derived period
carries its source and confidence, and gaps stay visible. Bad: 10 months of the
past are blank, and department attribution for a provider is only as good as the
department recorded on their encounters.

## Cost if we are wrong

If a provider's recorded department is unreliable, reports show a defensible
"recorded department" rather than a quiet guess. The confidence column makes the
weakness auditable.

## What would make us revisit

The source adding provider assignment history, which replaces the derived
periods with authoritative ones.
