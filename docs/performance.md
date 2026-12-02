# Performance

Same queries, same data, same machine, before and after the reporting layer.
Every number below is in milliseconds and comes from a file in
`results/measurements/`. All of them come from the run of
`./run_all.sh --measure` on 2 December 2026.

## Method

- `scripts/measure.py`: one **cold** run immediately after restarting the
  database container, so PostgreSQL starts with empty shared buffers, then five
  **warm** runs in one session. The tables report the median of the five.
- The brief asks for the program's shared measurement template. It was not in
  the bundle, so `measure.py` is my own implementation of the method the brief
  describes (README, "What was provided and what I wrote").
- Timings are client-side `psql \timing`, so they include the small cost of
  `docker compose exec`.
- Two scales: 4× (554,752 encounters, the brief's "half a million") and 12×
  (1,664,256 encounters, three times that factor). Factor 4 as the default is my
  choice, because the brief's generator was not supplied.
- `EXPLAIN (ANALYZE, BUFFERS)` plans for every query: `results/scaled/` for the
  source, `results/layer/` for the layer, `results/alternatives/` for the live
  pair join.
- `factor_1.csv`, `factor_4.csv` and `factor_12.csv` are an earlier source-only
  set, taken before the container's shared memory was raised to 512 MB. They
  are superseded and kept only as history.

## Environment

8 CPUs, 16.6 GB RAM, PostgreSQL 16.15 in Docker, image defaults:
`shared_buffers` 128 MB, `work_mem` 4 MB, `effective_cache_size` 4 GB,
`max_parallel_workers_per_gather` 2. Recorded in
`results/measurements/environment.txt`.

## At 554,752 encounters

| Question | Source cold | Source warm | Layer cold | Layer warm | Speed-up (warm) |
|---|---|---|---|---|---|
| Busy by specialty | 2,029.3 | 2,252.0 | 4.2 | 2.4 | 938× |
| Diagnosis and procedure pairs | 2,836.2 | 2,306.4 | 2.1 | 0.5 | 4,613× |
| Readmissions by specialty | 2,246.8 | 1,905.8 | 161.6 | 151.5 | 12.6× |
| Revenue by specialty | 1,734.8 | 1,609.6 | 5.1 | 1.6 | 1,006× |

Raw: `results/measurements/baseline_4x.csv`, `layer_4x.csv`.

## At 1,664,256 encounters

| Question | Source cold | Source warm | Layer cold | Layer warm | Speed-up (warm) |
|---|---|---|---|---|---|
| Busy by specialty | 6,131.5 | 5,182.0 | 4.4 | 2.6 | 1,993× |
| Diagnosis and procedure pairs | 8,022.5 | 7,615.7 | 2.1 | 0.6 | 12,693× |
| Readmissions by specialty | 8,012.5 | 8,247.2 | 405.5 | 413.5 | 19.9× |
| Revenue by specialty | 3,266.7 | 3,301.8 | 3.3 | 1.4 | 2,358× |

Raw: `results/measurements/baseline_12x.csv`, `layer_12x.csv`.

## Budget

The provisional target is 2 seconds per report at 12×. The slowest layer report
at that scale, cold or warm median, is readmissions at 413.5 ms, 21% of the
budget. The other three are under 5 ms. The slowest single warm run of any
layer report was 428.5 ms.

The source queries miss the budget at 12× by 1.7× to 4.1×. At 4× two of the four
already miss it warm (busy by specialty and pairs), and three miss it cold.

Readmissions is the one layer report that still reads the fact table rather than
a summary: it counts two pre-computed flags across every discharge. That is
why it grows from 151.5 ms to 413.5 ms as the data triples, while the summary
reports stay flat.

## Why question 2 reads a summary

The pair report first joined the diagnosis and procedure tables live
(`sql/45_alternatives/02_pairs_live_join.sql`). Inside the layer it measured
2,531.7 ms warm at 4× and 7,024.2 ms at 12×, 3.5 times the budget, with each
worker's sort spilling to disk: 32 to 35 MB at 4×, about 100 MB at 12×
(`results/measurements/pairs_live_join_*.csv`,
`results/alternatives/factor_*/02_pairs_live_join.explain.txt`). Pre-computing
the pairs at refresh brought it to 0.6 ms. See the ADR-004 amendment.

## Refresh cost

The nightly rebuild is the price of those numbers:

| Scale | Refresh duration |
|---|---|
| 138,688 encounters | 30 s |
| 554,752 encounters | 1 min 35 s |
| 1,664,256 encounters | 5 min 53 s |

Durations are the start and finish stamps in `results/refresh/healthtech.log`,
`healthtech_x4.log` and `healthtech_x12.log`. They include the validation and
the health check that run before the swap; the swap itself is one rename.

## Reproducibility

`./scripts/verify_rebuild.sh` creates an empty database, loads the 4× CSVs
through the provided `schema.sql` and my `sql/00_load_scaled.sql`, refreshes it,
and compares all four reports with `healthtech_x4`. Validation passed (`0|`) and
all four reports were identical, then the database was dropped
(`results/refresh/rebuild_check.txt`).

The whole build, `./run_all.sh --measure`, took 938 s (15 min 38 s) from a
running container, including every measurement above.

## What these numbers do not show

- Cold means the database restarted; the host file cache is not flushed, so cold
  is optimistic.
- One machine, image defaults, no concurrent load. Another hospital's hardware
  will produce different absolute numbers, though the shape should hold.
- The layer's figures depend on the nightly rebuild. Between refreshes, the
  reports are as fresh as the last rebuild, not as fresh as the clinical system.
- The scaled data copies each visit, so growth adds visits per patient, not new
  patients. A network that grows by adding patients would stress the patient
  dimension more and the readmission lookups less.
