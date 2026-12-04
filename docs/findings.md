# Data diagnosis: HealthTech clinical extract

What I checked: duplicates, orphaned references, missing values, impossible
dates, category drift, money that does not add up, time coverage, specialty
consistency, and whether procedures relate to diagnoses. Every count below comes
from a query saved in `sql/20_diagnosis/`, with its raw output in
`results/diagnosis/`.

Checked on the 138,688-encounter extract. Every defect found here reappears at
the same rate in the 4× and 12× copies, because the generator replicates rows
with the same values.

## Findings, ranked by risk to the client

| # | Finding | Detected by | Evidence | Impact in client terms | Risk | Fix or decision |
|---|---|---|---|---|---|---|
| 1 | Procedures bear no clinical relationship to the diagnoses on the same encounter | `10_procedure_diagnosis_link.sql` | All 15 CPT codes pair with all 37 ICD-10 codes at 15,600–16,600 rows each. On delivery diagnosis O80, the top procedures are psychotherapy (850), blood count (805), intubation (792), obstetric care (780), chemotherapy (771) | The "conditions and treatments" report would tell Dr. Mensah that chemotherapy accompanies 771 deliveries. The answer to question 2 from this extract is meaningless | High | Build question 2, label its output as unreliable, and ask the source team whether procedure linkage is broken in the feed |
| 2 | The literal 30-day readmission definition counts follow-up visits | `08_consistency.sql` | 33,226 of 138,123 discharges return within 30 days (24.1%); 22,185 of those returns (67%) are outpatient; 2,247 start on the discharge day; 1,648 have a `planned_readmission` disposition | The penalty the board is worried about would be computed at 24%, inflated by ordinary follow-ups. Money and reputation rest on the number | High | Unplanned inpatient or emergency returns only (decision 2); literal definition kept as a sensitivity |
| 3 | `payment_status` contradicts the amounts | `06_amounts.sql` | 9,056 rows (16.7% of "paid") have zero paid; collections sit near 69% in all four statuses: paid 69.3%, partially paid 69.5%, outstanding 68.6%, written off 69.4% | Any "outstanding vs collected" report built on status is wrong. Status cannot be trusted | High if used | Treat amounts as the truth and use status only as a flag |
| 4 | Duplicate billing rows on the same encounter | `09_targeted_followups.sql` | 421 encounters carry 842 billing rows with identical amounts and dates, for 1,748,660.96 in charges; example 727.32 twice on encounter 1000209 | Revenue overstated by 0.66% when summed naively, and worse on any per-encounter average | Medium | Dropped at load time (decision 3) |
| 5 | Patients recorded as dying are seen again | `09_targeted_followups.sql` | 1,812 patients have an `expired` discharge and 10,352 later encounters | Patient counts and readmission denominators include people recorded dead. A clinical-safety problem if published | High if published | Visits kept, contradiction flagged, no mortality reporting yet (decision 4) |
| 6 | References to rows that do not exist | `02_orphaned_references.sql` | 311 billing rows (0.23%), 240 encounters with an unknown provider (0.17%), 95 with an unknown patient (0.07%) | Revenue and visit counts are understated, and the loss is silent: inner joins drop the rows without error | Medium | Encounters are kept with the missing patient or provider set to "unknown" (key -1) and counted by the health monitor. Bills on encounters that do not exist cannot be attached to a visit, so they are left out and reconciled to the cent in `results/refresh/billing_reconciliation.txt` |
| 7 | Impossible dates and sequences | `04_dates.sql`, `09_targeted_followups.sql` | 180 discharges before admission; 159 procedures after discharge; 112 procedures after the window ends on 2026-08-31; 24 births in the future; 57 patients born after their first visit; earliest birth 1860-02-19 | Negative lengths of stay and procedures that happen after the patient left. Readmission windows misfire | Medium | Kept as recorded and counted here. No report uses length of stay. The readmission flags exclude an encounter from matching itself, so a visit that ends before it starts cannot count as its own return. Excluding these rows outright is an open question for the source team |
| 8 | Encounters with more than one primary diagnosis | `01_duplicates_and_keys.sql` | 1,515 encounters, 1,517 extra primaries | "The primary diagnosis" is ambiguous, and a pair count that counts rows instead of visits double counts | Medium | All diagnoses are kept with their flag. Question 2 counts distinct encounters per pair, so a visit is counted once however many primaries it carries. No report picks a single primary |
| 9 | Department is missing for 10 of 24 months | `07_coverage.sql` | 2024: 100% missing; 2025: 49.7%; complete from 2025-07. 57,434 encounters (41.4%) have no department, so 14 months carry it and 10 do not | Department reports are impossible before July 2025. Not an error: the schema comment records a system upgrade | Medium | Report by specialty, which is always present; treat department as a 2025-07 onward view |
| 10 | Sex is recorded in ten different codes | `05_categories.sql` | 10 values: F, f, Female, M, m, Male, U, 1, 2, and missing (NULL). 6,712 rows are 1/2, 3,403 U, 3,372 missing, so 13,487 (33%) cannot be read as male or female | Any sex-based breakdown splits into ten lines or drops a third of patients | Low for the four questions | The layer maps the obvious spellings to F and M and treats 1, 2, U and missing as unknown until someone supplies the codebook for 1 and 2 |
| 11 | Encounters with no bill | `06_amounts.sql` | 2,806 encounters (2.0%) | Revenue per visit is understated if the denominator is all visits | Low | Report billed and unbilled separately |
| 12 | Open encounters carry a discharge disposition | `03_completeness.sql`, `09_targeted_followups.sql` | 565 encounters have no discharge date and all 565 have a disposition, 11 of them `expired` | A "discharged" count that reads disposition includes patients still in care | Low | Treat disposition as unknown when there is no discharge date |
| 13 | Whitespace and minor drift | `01_duplicates_and_keys.sql`, `08_consistency.sql` | 277 patient names with leading or trailing spaces; 1,397 encounters (1.0%) where the encounter specialty differs from the provider's specialty | Small join and grouping errors; the 1.0% disagreement is small enough to keep | Low | Trim on load; flag the disagreement rather than overwrite it |
| 14 | Encounters that overlap in time for the same patient | `11_overlaps.sql` | 606 overlapping pairs across 520 patients; 63 pairs both inpatient; 561 cross a specialty change. One patient has an inpatient stay inside a 14-day emergency stay | "Where was the patient" has two answers on the same day, and department or specialty attribution double counts | Low | Keep, but never attribute a patient to one department on an overlap day |

## Decisions taken

| # | Decision | Answer |
|---|---|---|
| 1 | Question 2 output | Built as specified, with a visible warning that the pairs carry no clinical signal in this extract. Recommend the source team check procedure linkage |
| 2 | Readmission definition | Unplanned inpatient or emergency returns within 30 days; outpatient, same-day and `planned_readmission` returns excluded. The literal definition is reported alongside as a sensitivity |
| 3 | Duplicate billing rows | Dropped at load time, so 1,748,660.96 of duplicated charges never enters the layer. Raw extract keeps them |
| 4 | Patients marked `expired` | Visits kept, contradiction flagged, no mortality reporting until the source team confirms what the code means |
| 5 | Impossible dates (finding 7) | My call: kept and counted, not excluded. No report uses length of stay, and the readmission flags never let a visit match itself, so exclusion would change numbers without protecting any report |

## Looked wrong, isn't

- **90,986 stays of zero days.** 99.9% of outpatient encounters are admitted and discharged the same day, against 17.7% of inpatient and 18.5% of emergency. Same-day is how outpatient care is recorded, not a defect.
- **The extract covers 24 continuous months with all 12 specialties in every month.** No gaps to explain.
- **Category names that reports group by are spelled one way.** Specialty,
  department, hospital, city, region, payer, payment status, visit type,
  admission source, disposition and both code columns have the same number of
  distinct values with case and surrounding spaces ignored, and no padded
  values (`05_categories.sql`, second result). Sex is the only column that
  collapses (9 stored spellings to 7), and that is finding 10.
- **Dates are stored as dates and money as numeric.** Nothing needed parsing. There is no currency column, so a mix of currencies cannot be ruled out, only noted as unverified in the memo.
- **`department_id` empty for all of 2024.** The schema comment records that the column was added in a system upgrade. Explained, but the coverage limit above still stands.
- **430 patient groups sharing a name, date of birth and city.** Twins and common names exist. Not proof of duplication, so nothing gets merged.
- **262 encounter groups sharing patient, provider, day and type.** Two visits in a day are possible. Left alone, flagged only.
- **141 negative charges, 297,981.30 in total.** Spread across every payment status and payer, with no pattern. Consistent with refunds or adjustments posted as negative charges, not corruption. The layer nets them into charges, as the source does, and the health monitor tracks their share so a jump would be caught.

## What this means for the four questions

| Question | State of the data |
|---|---|
| 1. Busy by specialty, month by visit type | Usable. Specialty is present on every encounter and all 12 appear every month |
| 2. Diagnosis and procedure pairs | Not usable as a clinical signal. Procedures are unrelated to diagnoses in this extract |
| 3. Readmission by specialty | Computable, but the definition has to be fixed first or the rate is 24% of mostly follow-ups |
| 4. Revenue by specialty | Usable from amounts. Status is unreliable and duplicate rows must be handled |
