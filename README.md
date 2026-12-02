# HealthTech Analytics reporting layer

A separate reporting area beside HealthTech's clinical database, so the four
reports leadership asks for can be pulled up mid-meeting without touching the
system that runs bedside care. Built on PostgreSQL 16, refreshed nightly, and
measured at the client's size and at three times it.

## Results

Median of five warm runs per report:

| | Source schema | Reporting layer |
|---|---|---|
| Four reports, 554,752 encounters | 1.6–2.3 s | 0.0005–0.15 s |
| Four reports, 1,664,256 encounters | 3.3–8.2 s | 0.0006–0.41 s |

Budget: 2 s per report at 1.66M. Slowest layer report, cold or warm, is
readmissions at 413.5 ms, 21% of the budget. Raw data: `results/measurements/layer_4x.csv`, `layer_12x.csv`,
`baseline_4x.csv`, `baseline_12x.csv`. Method and limits:
[docs/performance.md](docs/performance.md).

Fourteen data problems are recorded and ranked in
[docs/findings.md](docs/findings.md). The one that changes what you can say out
loud: procedures in this extract are unrelated to the diagnoses on the same
visit, so the condition-and-treatment report is built but permanently flagged.

## What was provided and what I wrote

The lab bundle contained only `M04_Resources/`: the clinical `schema.sql`, the
`load.sql` script and eight CSVs. They are committed untouched in the first lab
commit and mounted read-only.

The brief also mentions a `docker-compose.yml`, a `.env.example`, a README,
`scale_up.py` and a shared measurement template. None of these were in the
bundle, so I wrote my own and they are mine, not the program's:

| Brief mentions | What I wrote instead | Consequence |
|---|---|---|
| `docker-compose.yml`, `.env.example` | [docker-compose.yml](docker-compose.yml), [.env.example](.env.example): PostgreSQL 16, image defaults | Settings are documented in `results/measurements/environment.txt` |
| `scale_up.py` and its default factor | [scripts/scale_up.py](scripts/scale_up.py) | I chose factor 4 as the default because it reproduces the brief's "about half a million encounters" (554,752); 3× is factor 12 |
| Shared measurement template | [scripts/measure.py](scripts/measure.py) | Follows the method the brief describes: one cold run plus the median of five warm runs |

If the program's own generator uses a different default factor, the timings
here are at my factor, not theirs. Everything else in the repository, including
every check and test, is my own work.

## Quick start

Prerequisites: Docker Desktop (or Docker Engine) with Compose v2, Python 3.10 or
later (tested on 3.15.2), and a Bash shell: Git Bash on Windows, Terminal on
macOS or Linux. The Python scripts use the standard library only, so there is no
`requirements.txt` to install. No PostgreSQL client is needed on the host;
every command runs `psql` inside the container.

```bash
cp .env.example .env        # then set POSTGRES_PASSWORD
./run_all.sh                # postgres, three databases, three layers, health checks
```

On Windows, run these from Git Bash, not PowerShell. The scripts set
`MSYS2_ARG_CONV_EXCL` so Git Bash does not rewrite container paths. If `python`
is not on the path on macOS or Linux, use `python3`.

That builds the sample extract (138,688 encounters), the 4× copy (554,752) and
the 12× copy (1,664,256), loads all three, rebuilds the reporting layer in each,
and saves every report's output and plan under `results/layer/`. The scaled
CSVs are generated on the first run and reused after that; they are ignored by
git, and `python scripts/scale_up.py --factor 4 --out scaled/factor_4`
regenerates one by hand.

`./run_all.sh --measure` also re-times every report at both scales. That full
run took 15 minutes 38 seconds on this machine, with the scaled CSVs already
generated.

## Running the reports

```bash
docker compose exec -T db psql -U healthtech -d healthtech_x4 \
    -f - < sql/40_reports/01_busy_by_specialty.sql
```

Same for `02_diagnosis_procedure_combos.sql`, `03_readmission_by_specialty.sql`
and `04_revenue_by_specialty.sql`. All four read the `reporting` schema and take
milliseconds.

## Tests and benchmarks

```bash
./scripts/healthcheck.sh healthtech_x12    # 14 data checks, exit 1 on failure
./scripts/refresh.sh healthtech_x12        # rebuild, validate, health check, swap
./scripts/demo_gate.sh healthtech_x4       # a broken build is refused, live layer unchanged
./scripts/verify_rebuild.sh                # fresh database from the 4x CSVs, reports compared
./scripts/run_diagnosis.sh healthtech      # the diagnosis queries, raw output
./scripts/run_reports.sh sql/40_reports healthtech_x12 results/layer/factor_12
python scripts/measure.py --label layer_12x --database healthtech_x12 \
    --sql-dir sql/40_reports --runs 5
```

The lab bundle has no test suite. The checks above are mine: 13 validation
checks inside every refresh (`sql/30_layer/03_validate.sql`), the 14 health
checks, the gate demo and the rebuild comparison.

## Repo map

```
docker-compose.yml            PostgreSQL 16; provided resources mounted read-only
.env.example                  connection settings, no secrets
run_all.sh                    rebuild everything from a clean checkout
scripts/
  scale_up.py                 grow the extract by copying encounters and children
  load_scaled.sh              create healthtech_x<N> and load a scaled extract
  refresh.sh                  build reporting_build, validate, health check, swap
  healthcheck.sh              14 checks, writes results/health/<db>.md
  demo_gate.sh                injects a broken bill into a build, shows the gate refuse it
  verify_rebuild.sh           rebuilds from the 4x CSVs and compares the four reports
  measure.py                  one cold run plus median of five warm runs
  run_reports.sh              runs a folder of queries, saves output and EXPLAIN plans
  run_diagnosis.sh            the diagnosis queries
sql/00_load_scaled.sql        my load script for scaled data, adapted from load.sql
sql/10_baseline/              the four questions against the untouched schema
sql/20_diagnosis/             duplicate, orphan, date, money and definition checks
sql/30_layer/                 schema, load, validation, atomic swap, reconciliation
sql/40_reports/               the four questions against reporting
sql/45_alternatives/          the live pair join that ADR-004 replaced, kept to re-measure
sql/50_health/                health checks and the injected-fault demo
sql/60_figures/               network-wide figures quoted in the client memo
docs/
  findings.md                 14 findings ranked by risk, plus "looked wrong, isn't"
  performance.md              before/after, method, environment, limits
  improvement.md              the data health monitor and what it is worth
  memo-to-dr-mensah.md        one-page client memo
  nosql-memo.md               document store vs relational, per workload
  diagrams.md                 source ERD, target ERD, refresh sequence
  self-audit.md               rubric checklist with evidence and gaps
  adr/                        six decision records
results/
  baseline/                   sample-scale answers and plans against the source
  scaled/                     4× and 12× answers and plans against the source
  layer/                      4× and 12× answers, plans and memo figures from the layer
  alternatives/               plans for the replaced live pair join
  diagnosis/                  raw diagnosis output
  load/                       scaled load logs and row counts
  measurements/               timings, environment
  refresh/                    refresh, reconciliation and rebuild-check logs
  health/                     health pages, gate demo, fault demo, monitor timing
M04_Resources/                provided schema, load script and CSVs (read-only)
```

## Design

One row per encounter in `fact_encounter`, surrounded by five reference tables;
diagnoses, procedures and bills hang off it at their own grain. Three summaries
are built at refresh: volume by specialty and month, revenue by specialty and
month, and diagnosis-procedure pairs. Provider department history is a table of
observed periods. Diagrams: [docs/diagrams.md](docs/diagrams.md).

The nightly refresh builds into `reporting_build`, checks the build against the
source (row counts, the money identity, readmission coverage, summary totals),
runs the health checks, then replaces `reporting` in one transaction. A failure
at any step leaves the previous layer live.

## Refresh schedule

Once a night at 02:00 server time, when bedside traffic is lowest and well
before the working day. Reports are therefore "as of last night", and each
report's freshness is visible as "hours since the layer was built" on the health
page. The schedule entry for the database server:

```
0 2 * * *  cd /opt/healthtech-reporting && ./scripts/refresh.sh healthtech >> results/refresh/cron.log 2>&1
```

This line was not installed here: the lab ran on a Windows laptop. The command it
calls was run, and its logs are in `results/refresh/`. On Windows Server the
same command goes in Task Scheduler through Git Bash. A failed refresh exits 1
and leaves the previous night's layer live, so the scheduler's failure alert is
the signal to look at the log.

## Decisions

| ADR | Question |
|---|---|
| [001](docs/adr/ADR-001-encounter-grain.md) | What one row of the central table means |
| [002](docs/adr/ADR-002-reporting-schema.md) | Reporting schema vs second database vs indexes on the clinical tables |
| [003](docs/adr/ADR-003-diagnosis-procedure-bridges.md) | How the diagnosis-procedure many-to-many is handled |
| [004](docs/adr/ADR-004-refresh-and-precomputation.md) | What is pre-computed, and how a refresh swaps |
| [005](docs/adr/ADR-005-provider-department-history.md) | How provider department history is tracked and how much is lost |
| [006](docs/adr/ADR-006-readmission-rule.md) | What counts as a readmission |

Client documents: [memo](docs/memo-to-dr-mensah.md),
[NoSQL memo](docs/nosql-memo.md), [findings](docs/findings.md),
[self-audit](docs/self-audit.md).

## Known limitations

- The layer is as fresh as the last nightly rebuild, not as fresh as the
  clinical system. Every report should be read as "as of last night".
- Cold timings restart PostgreSQL but do not flush the host file cache, so they
  are optimistic.
- All timings come from one machine with PostgreSQL defaults. Absolute numbers
  will differ elsewhere; the before/after shape should hold.
- Department exists only from July 2025, so 10 of the 24 months cannot be
  reported by department. Provider department history is medium confidence.
- Procedures are unrelated to diagnoses in this extract; the pairs report is a
  demonstration of the layer, not clinical evidence.
- The health-check thresholds are this project's choices, not agreed clinical
  or financial limits.
- The refresh runs as the database owner here, because the container has one
  login. Production should give it a role that can only read `clinical`
  (ADR-002).
- The scale factor, generator and measurement script are mine, because the
  bundle did not include the program's versions (see "What was provided").
