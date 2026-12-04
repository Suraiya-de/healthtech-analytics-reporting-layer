# Reports you can open in a meeting

**For:** Dr. Efua Mensah, Director of Clinical Informatics, HealthTech Analytics
**Date:** 4 December 2026

## What you asked for, and what we built

You needed four reports fast enough to open mid-meeting without loading the
clinical system, plus a view on adding indexes or moving to MongoDB. We built a
separate reporting area that copies the clinical data every night at 02:00,
checks the copy before it goes live, and never writes to the clinical system.
Analysts can read it and cannot see the clinical tables.

| Typical time to open | Clinical system today, 555,000 visits | Reporting area, 555,000 visits | Reporting area, 1.66 million visits |
|---|---|---|---|
| Slowest of the four | 3.1 seconds | 0.17 seconds | 0.46 seconds |
| Fastest of the four | 2.0 seconds | under 0.01 seconds | under 0.01 seconds |

Your budget was two seconds per report at three times today's size. The slowest
report uses about a quarter of it. Indexes on the clinical system would speed up these
queries but keep the load that made your DBA lock analysts out, and slow every
clinical write. MongoDB would lose the links between visits, bills and diagnoses
that the four reports depend on. A separate note covers where MongoDB would fit.

## What we found

**The condition-and-treatment report cannot be trusted yet.** Every procedure
code appears with every diagnosis code at almost the same frequency. On normal
deliveries the system records psychotherapy 3,352 times and intubation 3,156
times. The report exists and prints this warning on every line.

**Readmissions: 11.0%, not 24%.** Counting any visit within 30 days gives
24.2%, because most returns are routine follow-ups. Counting only unplanned
inpatient or emergency returns gives 11.0%. Both figures appear side by side in
the report. Specialties range from 10.7% (Nephrology, Pulmonology) to 12.1%
(General Surgery), too narrow a spread to single any one out.

**The payment status field cannot be trusted.** 36,120 bills marked "paid" show
nothing paid. Every status collects about 69% of charges, so the reports use
the amounts and ignore the status. 69.4% of charges are collected overall.

**Departments exist only from July 2025.** The 10 months before that cannot be
recovered. Where each doctor worked is now recorded month by month from their
visits, which is a reasonable but indirect source.

## What I recommend, in order

1. Ask the clinical system team to check how procedures are linked to visits.
   About two weeks of their time. Until then, the treatment report stays flagged.
2. Agree the readmission definition with the payer and finance before the
   penalty year. A few days. 24% and 11% lead to very different conversations.
3. Ask what "expired" means. 1,812 patients are recorded as dying and then seen
   again. Publish no mortality figure until this is settled.
4. Keep the nightly refresh. It takes under ten minutes at three times today's size.
   If a night's refresh fails, the previous night's reports stay up and the
   data health page says so.

## What I couldn't verify

- Whether procedures are truly unrelated to diagnoses, or the extract lost the
  link.
- What "expired" means in your system.
- Whether all charges are in one currency; there is no currency field.
- Speed on your hardware: every timing came from one machine.
- Whether the department on a visit is the doctor's home department.
- How your growth will look: the test data grows by adding visits to existing
  patients, not new patients.
