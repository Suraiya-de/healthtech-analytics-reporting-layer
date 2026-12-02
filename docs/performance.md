# Performance

Same queries, same data, same machine, before and after the reporting layer.
Every number below is in milliseconds and comes from a file in
`results/measurements/`.

## Method

- `scripts/measure.py`: one **cold** run immediately after restarting the
  database container, so PostgreSQL starts with empty shared buffers, then five
  **warm** runs in one session. The table reports the median of the five.
- Timings are client-side `psql \timing`, so they include the small cost of
  `docker compose exec`.
- Two scales: 4× (554,752 encounters, the brief's "half a million") and 12×
  (1,664,256 encounters, three times that factor).
- The source queries were re-measured after the container's shared memory was
  raised to 512 MB, so before and after run under identical settings. The
  earlier set (`results/measurements/factor_4.csv`, `factor_12.csv`) was taken
  before that change and is superseded.

## Environment

8 CPUs, 16.6 GB RAM, PostgreSQL 16.15 in Docker, image defaults:
`shared_buffers` 128 MB, `work_mem` 4 MB, `effective_cache_size` 4 GB,
`max_parallel_workers_per_gather` 2. Recorded in
`results/measurements/environment.txt`.

## At 554,752 encounters

| Question | Source cold | Source warm | Layer cold | Layer warm | Speed-up |
|---|---|---|---|---|---|
| Busy by specialty | 1,649.4 | 1,688.1 | 5.3 | 3.4 | 496× |
| Diagnosis and procedure pairs | 2,600.7 | 2,579.0 | 2.6 | 0.7 | 3,684× |
| Readmissions by specialty | 2,162.2 | 2,250.0 | 321.0 | 240.8 | 9.3× |
| Revenue by specialty | 1,936.0 | 1,781.2 | 6.3 | 2.4 | 742× |

Raw: `results/measurements/baseline_4x.csv`, `layer_4x.csv`.

## At 1,664,256 encounters

| Question | Source cold | Source warm | Layer cold | Layer warm | Speed-up |
|---|---|---|---|---|---|
| Busy by specialty | 6,963.7 | 5,919.9 | 5.3 | 3.5 | 1,691× |
| Diagnosis and procedure pairs | 9,204.8 | 8,660.6 | 2.6 | 0.9 | 9,623× |
| Readmissions by specialty | 9,917.6 | 12,082.7 | 568.0 | 615.1 | 19.6× |
| Revenue by specialty | 4,280.6 | 4,521.3 | 4.8 | 1.7 | 2,660× |

Raw: `results/measurements/baseline_12x.csv`, `layer_12x.csv`.

## Budget

The provisional target is 2 seconds per report at 12×. The slowest measurement
of any report, cold or warm, at that scale is readmissions at 615.1 ms, which is
31% of the budget. The other three are under 6 ms.

The source queries miss the same budget at 12× by 2.3× to 6.0×, and two of the
four (pairs and readmissions) already miss it at 4×.

## Refresh cost

The nightly rebuild is the price of those numbers:

| Scale | Refresh duration |
|---|---|
| 554,752 encounters | 88 s |
| 1,664,256 encounters | 4 min 10 s |

Logs: `results/refresh/healthtech_x4.log`, `healthtech_x12.log`. Most of the
duration is loading 13 tables and computing three summaries plus the readmission
flag; the swap itself is instantaneous.

## Reproducibility

A fresh database (`healthtech_rebuild`) was created, loaded from the 4× CSVs
through the provided `schema.sql` and our `sql/00_load_scaled.sql`, then
refreshed. Validation passed (`0|`), and all four reports produced byte-identical
output to the existing layer: 864, 25, 12 and 288 rows. Log:
`results/refresh/healthtech_rebuild.log`.

There is no test script in the bundle, so no provided test could be run
unmodified. That gap is recorded rather than substituted with our own tests.

## What these numbers do not show

- Cold means the database restarted; the host file cache is not flushed, so cold
  is optimistic.
- One machine, image defaults, no concurrent load. Another hospital's hardware
  will produce different absolute numbers, though the shape should hold.
- The layer's figures depend on the nightly rebuild. Between refreshes, the
  reports are as fresh as the last rebuild, not as fresh as the clinical system.
- Readmission timings vary more than the others between runs (9.9 s cold against
  12.1 s warm at 12× on the source), because the plan uses parallel workers on a
  join that spills.
