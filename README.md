# HealthTech Analytics reporting layer

A separate reporting area beside HealthTech's clinical database, so the four
reports leadership asks for can be pulled up mid-meeting without touching the
system that runs bedside care. Built on PostgreSQL 16, refreshed nightly, and
measured at the client's size and at three times it.

## Results

| | Source schema | Reporting layer |
|---|---|---|
| Four reports, 554,752 encounters | 1.7–2.6 s | 0.001–0.24 s |
| Four reports, 1,664,256 encounters | 4.5–12.1 s | 0.001–0.62 s |

Budget: 2 s per report at 1.66M. Slowest report, cold or warm, is 615 ms.
Raw data: `results/measurements/layer_4x.csv`, `layer_12x.csv`,
`baseline_4x.csv`, `baseline_12x.csv`. Method and limits:
[docs/performance.md](docs/performance.md).

Fourteen data problems are recorded and ranked in
[docs/findings.md](docs/findings.md). The one that changes what you can say out
loud: procedures in this extract are unrelated to the diagnoses on the same
visit, so the condition-and-treatment report is built but permanently flagged.

## Quick start

Prerequisites: Docker with Compose, Python 3.10+, and a `.env` file. No
PostgreSQL client is needed on the host; every command runs `psql` in the
container.

```bash
cp .env.example .env        # then set POSTGRES_PASSWORD
./run_all.sh                # postgres, three databases, three layers, health checks
```

That builds the sample extract (138,688 encounters), the 4× copy (554,752) and
the 12× copy (1,664,256), loads all three, and rebuilds the reporting layer in
each. It took 8 minutes 50 seconds on this machine, most of it the 12× load and
rebuild.

Add `--measure` to re-time every report at both scales afterwards (about 12
more minutes).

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
./scripts/run_diagnosis.sh healthtech      # the diagnosis queries, raw output
python scripts/measure.py --label layer_12x --database healthtech_x12 \
    --sql-dir sql/40_reports --runs 5
```

There is no test script in the provided bundle. The validation and health checks
written here are ours, and are labelled as ours in
[docs/improvement.md](docs/improvement.md).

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
  measure.py                  one cold run plus median of five warm runs
  run_baseline.sh             the four questions against clinical.*
  run_diagnosis.sh            the diagnosis queries
sql/00_load_scaled.sql        our load script for scaled data
sql/10_baseline/              the four questions against the untouched schema
sql/20_diagnosis/             duplicate, orphan, date, money and definition checks
sql/30_layer/                 schema, load, validation, atomic swap, reconciliation
sql/40_reports/               the four questions against reporting
sql/50_health/                health checks and the injected-fault demo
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
  baseline/                   sample-scale answers and plans
  scaled/                     4× and 12× answers and plans
  diagnosis/                  raw diagnosis output
  measurements/               timings, environment
  refresh/                    refresh and reconciliation logs
  health/                     health pages per database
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
runs the health checks, then replaces `reporting` in one transaction. A failure at any step leaves the previous layer live.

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
- There was no test script in the bundle, so no supplied test was run unmodified.
