# Reports you can open in a meeting

**For:** Dr. Efua Mensah, Director of Clinical Informatics, HealthTech Analytics
**Date:** 2 December 2026

## What you asked for

Four reports fast enough to open during a leadership meeting, without adding
load to the clinical system your staff depend on. A professional view on the two
proposals on the table: add indexes to the clinical database, or move it to
MongoDB. And an honest account of the data behind the reports, including the
readmission definition you suspected had holes.

## What we built

A separate reporting area beside the clinical system. It is rebuilt every night
from a read-only copy of the clinical data, checked against the source before it
replaces the previous night's version, and it never writes to the clinical
system. Analysts can read the reports and cannot see the clinical tables at all.

## Does it meet the bar

| | Today (555,000 visits) | Three times that (1.66 million) |
|---|---|---|
| These four reports, as built | 3 to 241 milliseconds | 1 to 615 milliseconds |
| The same four against the clinical system | 1.7 to 2.6 seconds | 4.5 to 12.1 seconds |

A millisecond is a thousandth of a second. Your budget was two seconds per
report at three times today's size; the slowest report now takes 0.615 seconds,
about a third of it.

On the two proposals: adding indexes to the clinical system would make these
particular queries faster, but the read load that made your DBA block analysts
would remain, every new index slows clinical writes, and it gives you none of
the monthly summaries. Moving to MongoDB would cost the joins that make the four
reports agree with each other. The separate reporting area is the cheaper and
safer of the three.

## What we found

**The condition-and-treatment report cannot be trusted yet.** Every one of the
15 procedure codes appears with all 37 diagnosis codes at almost identical
frequency. On visits for a normal delivery, the system records psychotherapy
3,352 times and intubation 3,156 times. Procedures look attached to visits at
random.
The report exists, as you asked, and every copy of it carries a warning until
the source team checks how procedures are linked.

**The readmission number hides a bigger problem than it shows.** Under the
literal wording, 24% of discharges are followed by a return within 30 days,
because two thirds of those returns are ordinary follow-up visits. Counting only
unplanned inpatient or emergency returns, the rate is 11.1%. Between specialties
it runs from 10.8% to 12.2%. That spread is too narrow to act on: on this
evidence, no specialty is "the one that keeps readmitting". If the penalty is
calculated on the literal definition, the difference between 24% and 11% is the
first thing to settle with the payer.

**The payment status field contradicts the amounts.** 36,120 bills, one in six
of those marked paid, are marked paid with nothing paid, and all four statuses
collect about 69% of charges. Overall 69.4% of charges are collected. The
reports use the amounts and ignore the status.

**Department can only be reported from July 2025.** The field was added in a
system upgrade then, so 10 of the 24 months have nothing. Provider department
history is now recorded going forward, built from the department on each
provider's visits, and the months before July 2025 cannot be recovered. Anyone
shown a department report from 2024 should be told this.

## What I recommend, in order

1. Ask the source team to check the procedure-diagnosis link. Weeks, their
   effort. Until then, question two stays flagged.
2. Agree the readmission definition with the payer and finance. Days, your and
   their time. The gap is 24% against 11%, and only one of them can be defended.
3. Ask the source team what "expired" means. Days. 1,812 patients are recorded
   as dying and then seen again, and no mortality figure should be published
   until that is settled.
4. Report departments from July 2025 onward only, and say so on the report.
   Already done in the layer.
5. Keep the nightly rebuild. If the reports ever need to be live during the day
   rather than as of last night, treat that as a separate piece of work.

## What I couldn't verify

- Whether procedures are genuinely unrelated to diagnoses, or the extract lost
  the link between them.
- What "expired" means in this system. It may not mean the patient died.
- Whether the charges are all in one currency. There is no currency field, so
  totals are only safe within this extract.
- The speed on your own hardware. Every timing came from one machine, with the
  database's cache warm apart from the deliberate cold runs.
- Whether the department recorded on a visit is the provider's home department.
  The history we built is honest about this and labels its confidence as medium.
- No test script came with the bundle, so nothing supplied could be run
  unmodified.
