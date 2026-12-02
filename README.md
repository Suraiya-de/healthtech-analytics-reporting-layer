# HealthTech Analytics reporting layer

Working repository for the HealthTech Analytics engagement: measure how the
clinical schema performs on the four leadership questions, then build a
reporting layer beside it that answers them inside the latency budget.

Two data scales are in play. The sample extract holds 138,688 encounters. The
generator grows it to 554,752 (the brief's "half a million") and to 1,664,256
(three times that) so timings show the pain and the headroom.

## Provenance

Instructor-provided, read-only, never edited: `M04_Resources/schema.sql`,
`M04_Resources/load.sql`, `M04_Resources/data/*.csv`.

Written for this engagement: `docker-compose.yml`, `.env.example`,
`scripts/scale_up.py`, `scripts/measure.py`, `scripts/load_scaled.sh`,
`scripts/run_baseline.sh`, `sql/00_load_scaled.sql`, `sql/10_baseline/*.sql`,
this README. The scaling generator and the timing harness are ours, not the
program's; the brief named both but neither was in the bundle.

## Quick start

Prerequisites: Docker with Compose, Python 3.10+. No host PostgreSQL client is
needed; every command runs `psql` inside the container.

Copy `.env.example` to `.env` and set `POSTGRES_PASSWORD`. `.env` is excluded
from git.

```bash
docker compose up -d --wait

# Load the provided extract unmodified.
docker compose exec -T -w /lab/M04_Resources db psql -U healthtech -d healthtech -v ON_ERROR_STOP=1 -f schema.sql
docker compose exec -T -w /lab/M04_Resources db psql -U healthtech -d healthtech -v ON_ERROR_STOP=1 -f load.sql

# Baseline answers and plans against the clinical schema as-is.
./scripts/run_baseline.sh
```

Scaled runs:

```bash
python scripts/scale_up.py --factor 4 --out scaled/factor_4
./scripts/load_scaled.sh 4
./scripts/run_baseline.sh healthtech_x4 results/scaled/factor_4
python scripts/measure.py --label factor_4 --database healthtech_x4 --runs 5
```

`scaled/` is generated and gitignored. Regenerate it with `scale_up.py`.

## Repo map

```
docker-compose.yml            PostgreSQL 16; given resources mounted read-only
.env.example                  connection settings, no secrets
scripts/scale_up.py           grows the extract by copying encounters and children
scripts/load_scaled.sh        creates healthtech_x<N> and loads a scaled extract
scripts/run_baseline.sh       runs the four queries, saves results and plans
scripts/measure.py            one cold run plus median of five warm runs
sql/00_load_scaled.sql        our load script for scaled data
sql/10_baseline/*.sql         the four questions against clinical.*
results/baseline/             sample-scale outputs and plans
results/scaled/               scaled outputs and plans
results/measurements/         timing CSVs and recorded environment
```

## Baseline timings

Milliseconds, client-side `psql \timing`, median of five warm runs and one cold
run after restarting the database instance.

| Question | 1× warm | 4× warm | 12× warm | 12× cold |
|---|---|---|---|---|
| Busy by specialty | 412 | 2,187 | 6,954 | 8,112 |
| Diagnosis/procedure pairs | 1,193 | 2,822 | 10,441 | 9,856 |
| Readmissions by specialty | 500 | 2,544 | 9,407 | 10,313 |
| Revenue by specialty | 534 | 1,978 | 5,940 | 6,608 |

Raw: `results/measurements/factor_1.csv`, `factor_4.csv`, `factor_12.csv`,
machine and settings in `results/measurements/environment.txt`.

## Known limitations

- Cold means PostgreSQL restarted with empty shared buffers; the host file cache
  is not flushed, so the cold numbers are optimistic.
- Timings include `docker compose exec` overhead, which is small but real.
- One machine, default PostgreSQL settings; numbers compare before to after,
  not to another host.
