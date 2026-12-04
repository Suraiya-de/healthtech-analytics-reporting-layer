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
| Hours since the build | PASS 0.2 (warns after 26) | The nightly refresh did not run and reports quote old data |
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

Status values in the table are from `results/health/healthtech_x4.md`.

**It blocks a bad build.** `scripts/demo_gate.sh` copies the live layer into a
build, adds one bill that breaks the revenue identity, and makes the same call
`refresh.sh` makes before its swap. Output, from
`results/health/gate_demo_healthtech_x4.txt`:

```
| bills where charge is not paid plus written off plus outstanding | integrity | 1 rows | FAIL |  |
**Overall: FAIL** — 10 pass, 0 warn, 1 fail, 3 info.
health check exit code: 1
RESULT: gate refused the build; live layer unchanged
```

The live layer's build time was the same before and after.

**It catches a fault inside the live layer too.**
`sql/50_health/02_injected_fault_demo.sql` adds the same broken bill inside a
transaction, runs the checks, and rolls back. The check reports FAIL and nothing
is left behind (`results/health/injected_fault_demo_healthtech_x4.txt`).

**It passes on the real build,** at both scales: 11 pass, 0 warn, 0 fail, 3 info
(`results/health/healthtech_x4.md`, `healthtech_x12.md`).

During development the monitor also stopped a real refresh, because one check
counted orphans inherited from the source as a build defect. That log was
overwritten by later runs, so I do not offer it as evidence; the gate demo above
is the reproducible proof. The check was split into the INFO line for inherited
orphans and the integrity check for references the build lost.

## What it is worth

- A broken build cannot reach a reader. Before this, a bad refresh would have been
  announced by whoever noticed a strange number in a meeting.
- The three known defects stay on the page every day. Nobody can hand Efua the
  numbers and call them clean without contradicting the page.
- The checks that used to be run by hand, if at all, now run in 2.4 seconds at
  555k visits and 6.8 seconds at 1.66M (`results/health/monitor_timing.txt`),
  inside a rebuild that already happens.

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
./scripts/demo_gate.sh healthtech_x4        # a broken build is refused
MSYS2_ARG_CONV_EXCL='*' docker compose exec -T db psql -U healthtech -d healthtech_x4 \
    -v sch=reporting -f /lab/sql/50_health/02_injected_fault_demo.sql
```
