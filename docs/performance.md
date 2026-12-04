# Performance

Same queries, same data, same machine, before and after the reporting layer.
Every number below is in milliseconds and comes from a file in
`results/measurements/`. All of them come from the run of
`./run_all.sh --measure` on 4 December 2026.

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
`max_parallel_workers_per_gather` 2; Python 3.15.2. Recorded in
`results/measurements/environment.txt`. The sample, 4× and 12× databases all
run in that one container, and the settings are instance-wide, so the file
covers every timing here even though it names the last database measured.

## At 554,752 encounters

| Question | Source cold | Source warm | Layer cold | Layer warm | Speed-up (warm) |
|---|---|---|---|---|---|
| Busy by specialty | 2,650.6 | 2,592.7 | 5.9 | 4.2 | 617× |
| Diagnosis and procedure pairs | 3,120.6 | 3,148.2 | 3.7 | 0.9 | 3,498× |
| Readmissions by specialty | 2,091.8 | 2,162.3 | 189.7 | 172.3 | 12.5× |
| Revenue by specialty | 1,955.4 | 1,998.6 | 7.1 | 1.9 | 1,052× |

Raw: `results/measurements/baseline_4x.csv`, `layer_4x.csv`.

## At 1,664,256 encounters

| Question | Source cold | Source warm | Layer cold | Layer warm | Speed-up (warm) |
|---|---|---|---|---|---|
| Busy by specialty | 7,541.6 | 6,925.5 | 6.6 | 4.5 | 1,539× |
| Diagnosis and procedure pairs | 13,061.9 | 9,659.7 | 4.1 | 1.5 | 6,440× |
| Readmissions by specialty | 11,247.1 | 9,715.3 | 524.0 | 456.7 | 21.3× |
| Revenue by specialty | 4,450.1 | 4,144.8 | 7.4 | 1.9 | 2,181× |

Raw: `results/measurements/baseline_12x.csv`, `layer_12x.csv`.

## Budget

The provisional target is 2 seconds per report at 12×. The slowest layer report
at that scale is readmissions: 524.0 ms cold (26% of the budget) and 456.7 ms
warm median (23%). The other three are under 8 ms cold and under 5 ms warm. The
slowest single warm run of any layer report was 501.4 ms.

The source queries miss the budget at 12× by 2.1× to 4.9× warm. At 4× three of
the four already miss it, warm and cold; revenue sits just under it at
1,998.6 ms warm.

Readmissions is the one layer report that still reads the fact table rather than
a summary: it counts two pre-computed flags across every discharge. That is
why it grows from 172.3 ms to 456.7 ms as the data triples, while the summary
reports stay flat.

## Why question 2 reads a summary

The pair report first joined the diagnosis and procedure tables live
(`sql/45_alternatives/02_pairs_live_join.sql`). Inside the layer it measured
3,201.7 ms warm at 4× and 10,911.4 ms at 12×, 5.5 times the budget, with each
worker's sort spilling to disk: 32 to 34 MB at 4×, about 100 MB at 12×
(`results/measurements/pairs_live_join_*.csv`,
`results/alternatives/factor_*/02_pairs_live_join.explain.txt`). Pre-computing
the pairs at refresh brought it to 1.5 ms. See the ADR-004 amendment.

## Refresh cost

The nightly rebuild is the price of those numbers:

| Scale | Refresh duration |
|---|---|
| 138,688 encounters | 35 s |
| 554,752 encounters | 1 min 54 s |
| 1,664,256 encounters | 9 min 14 s |

Durations are the start and finish stamps in `results/refresh/healthtech.log`,
`healthtech_x4.log` and `healthtech_x12.log`. They include the validation and
the health check that run before the swap; the swap itself is one rename.
The previous full run on 2 December, on the same laptop with less else running,
took 5 min 53 s at 1.66M (`results/refresh/healthtech_x12.log` at commit
e466416). Both fit easily in the night; plan on about ten minutes.

## Reproducibility

`./scripts/verify_rebuild.sh` creates an empty database, loads the 4× CSVs
through the provided `schema.sql` and my `sql/00_load_scaled.sql`, refreshes it,
and compares all four reports with `healthtech_x4`. Validation passed (`0|`) and
all four reports were identical, then the database was dropped
(`results/refresh/rebuild_check.txt`).

The whole build, `./run_all.sh --measure`, took 1,470 s (24 min 30 s) from a
running container, including every measurement above.

## What these numbers do not show

- Cold means the database restarted; the host file cache is not flushed, so cold
  is optimistic.
- Timings move with whatever else the laptop is doing. Between the run on
  2 December and this one, every source timing rose, by 13 to 36% warm and up to
  63% cold, with no change to the source queries' logic (compare `results/measurements/*.csv` at commit
  e466416). The before/after gap and the budget verdict did not change.
- One machine, image defaults, no concurrent database load. Another hospital's hardware
  will produce different absolute numbers, though the shape should hold.
- The layer's figures depend on the nightly rebuild. Between refreshes, the
  reports are as fresh as the last rebuild, not as fresh as the clinical system.
- The scaled data copies each visit, so growth adds visits per patient, not new
  patients. A network that grows by adding patients would stress the patient
  dimension more and the readmission lookups less.
