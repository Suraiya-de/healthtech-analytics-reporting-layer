# Data health: healthtech_rebuild

Checked at 2026-12-04T12:42:44Z against schema `reporting_build`.
This is the build that becomes live when the refresh commits.

| Check | Category | Value | Status | Note |
|---|---|---|---|---|
| encounters sourced from a missing patient or provider | source | 1340 rows | INFO | inherited from the source, kept at key -1 |
| patients with an expired discharge and later visits | definitions | 1812 patients | INFO | open question: owner is the clinical system team (memo recommendation 3); no mortality figure is published until they answer |
| procedure codes that pair with every diagnosis code | definitions | 15 codes | INFO | procedures unrelated to diagnoses; question 2 is flagged |
| bill rows whose encounter is absent | integrity | 0 rows | PASS |  |
| bills marked paid with nothing paid | money | 16.7 percent | PASS | known defect (finding 3), not clean: PASS means no drift from the 16.7% found at diagnosis; warns above 18, fails above 25 |
| bills where charge is not paid plus written off plus outstanding | integrity | 0 rows | PASS |  |
| difference between summary encounters and fact rows | integrity | 0 rows | PASS |  |
| eligible discharges with no readmission answer | completeness | 0 rows | PASS | every eligible discharge is true or false |
| encounters carrying a department | coverage | 58.6 percent | PASS | department exists from 2025-07 only |
| encounters whose patient or provider resolves but mapped to unknown | integrity | 0 rows | PASS | a reference that resolves in the source must never become unknown |
| encounters with more than one bill after deduplication | integrity | 0 rows | PASS |  |
| hours since the layer was built | freshness | 0.0 hours | PASS | the layer is as fresh as the last rebuild |
| months covered by the layer | coverage | 24 months | PASS | the extract spans 24 months |
| negative bills | money | 0.10 percent | PASS | treated as refunds |

**Overall: PASS** — 11 pass, 0 warn, 0 fail, 3 info.
