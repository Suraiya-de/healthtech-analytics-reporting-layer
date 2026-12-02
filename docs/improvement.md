# Improvement: a data health monitor that runs with every rebuild

**For:** Dr. Efua Mensah, HealthTech Analytics
**Status:** Built and running

## The problem it solves

The engagement starts with a sentence from the brief: Efua is told the data is
"fine", and she does not believe it. That distrust is justified. This extract has
14 recorded problems, including bills entered twice, patients marked dead and
then seen again, and procedures unrelated to the diagnoses they sit beside.

A findings memo answers that distrust once. It does not answer it next month,
when a new extract arrives, when a feed changes, or when someone quietly
"fixes" a column. The monitor answers it every night, in one page, with the
defects still listed rather than smoothed away.

## What it does

`scripts/healthcheck.sh` runs 14 checks and writes
`results/health/<database>.md`:

| Check | Status now | What a failure would mean |
|---|---|---|
| Encounters whose patient or provider resolves in the source but mapped to unknown | PASS 0 | The build lost a reference it should have found |
| Eligible discharges with no readmission answer | PASS 0 | Someone would read a missing answer as "not readmitted" |
| Bills where charge is not paid plus written off plus outstanding | PASS 0 | Revenue no longer adds up |
| Summary encounters against fact rows | PASS 0 | A monthly total disagrees with the detail |
| Bill rows whose encounter is absent | PASS 0 | Revenue attached to nothing |
| Encounters with more than one bill after deduplication | PASS 0 | Double counting came back |
| Months covered | PASS 24 | A month went missing |
| Encounters carrying a department | PASS 58.6% | Department reporting shrank beyond its known limit |
| Bills marked paid with nothing paid | PASS 16.7% | The status field drifted further from the amounts |
| Negative bills | PASS 0.10% | Refunds grew beyond a rounding |
| Hours since the build | PASS 0.1 | The layer is stale and reports would quote old data |
| Encounters sourced from a missing patient or provider | INFO 1,340 | Inherited from the source, kept at key -1 |
| Patients with an expired discharge and later visits | INFO 1,812 | Awaiting the source team's answer |
| Procedure codes pairing with every diagnosis code | INFO 15 | Question 2 stays flagged |

Three statuses matter:

- **FAIL** stops the refresh. The previous night's layer stays live and complete.
- **WARN** publishes, but puts the check at the top of the page.
- **INFO** is a known defect we are tracking, not a clean bill of health. The
  monitor does not pretend the data is fine; it keeps the accepted problems
  visible and shouts when they move.

## Evidence it works

**It blocks a bad build.** On its first run the monitor failed the refresh and
the swap did not happen (`results/refresh/healthtech_x4.log`, exit 1). The check
itself was wrong at that point, counting orphans inherited from the source as a
build defect; that is now a separate INFO line and the real check asks whether a
reference that exists in the source became unknown.

**It catches an injected fault.** `sql/50_health/02_injected_fault_demo.sql`
adds one bill that breaks the revenue identity, runs the checks with it present,
and rolls the transaction back:

```
bills where charge is not paid plus written off plus outstanding | integrity | 1 rows | FAIL
ROLLBACK
```

Nothing was left behind; the live layer is unchanged.

**It passes on the real build,** at both scales: 11 pass, 0 warn, 0 fail, 3 info
(`results/health/healthtech_x4.md`, `healthtech_x12.md`).

## What it is worth

- A broken build cannot reach a reader. Before this, a bad refresh would have been
  announced by whoever noticed a strange number in a meeting.
- The three known defects stay on the page every day. Nobody can hand Efua the
  numbers and call them clean without contradicting the page.
- The checks that used to be run by hand, if at all, now run in **2.5 seconds at
  555k visits and 8.3 seconds at 1.66M**, as part of a rebuild that already
  happens.

## Limits

- It checks the reporting layer's copy, not the clinical system itself. A defect
  introduced upstream shows up here only when it reaches the layer.
- The thresholds are mine. The percentage limits on paid-with-nothing-paid and
  negative bills should be agreed with the team that owns the source.
- INFO items are open questions, not approvals.

## How to run it

```bash
./scripts/healthcheck.sh healthtech_x4      # live layer
./scripts/refresh.sh healthtech_x4          # rebuild, checked before it swaps
psql -v sch=reporting -f sql/50_health/02_injected_fault_demo.sql   # fault demo
```
