# Self-audit against the rubric

Honest ratings, with the gap named in each case.

| Criterion | Weight | What satisfies it | Evidence | Rating | Remaining gap |
|---|---|---|---|---|---|
| Analyze: data diagnosis | 20% | Source queries timed cold and warm at both scales with plans; 14 findings ranked by risk, each with its detection query and raw count; a "looked wrong, isn't" section clearing eight patterns | `results/measurements/baseline_*.csv`, `results/scaled/`, `results/diagnosis/`, `docs/findings.md` | Strong | The outlier check is the weakest: the largest charge was compared to a percentile, not to its own diagnosis |
| Apply/Create: reporting layer | 20% | Four reports at 1.5–456.7 ms warm (slowest cold run 524.0 ms) at 1.66M against a 2 s budget, plans saved; source untouched; refresh builds, validates (13 build checks), runs the health gate (14 data checks) and swaps atomically; a fresh database reproduced identical reports | `results/measurements/layer_*.csv`, `results/layer/`, `results/refresh/`, `docs/performance.md` | Strong | Question 2's report is meaningless in this extract and can only be flagged, not fixed |
| Evaluate: reasoning | 20% | Six ADRs, each with a real alternative, its cost, and amendments where measurement changed a decision; provider history stated as 14 of 24 months at medium confidence; NoSQL memo by workload; literal readmission definition shown beside the chosen one | `docs/adr/`, `docs/nosql-memo.md`, `docs/findings.md` (Decisions taken) | Strong | Provider history confidence cannot be validated from this extract; it is inferred from encounter departments |
| Client memo | 20% | One page (about 580 words), no jargon, her four success criteria, findings with numbers, four ordered recommendations with effort, six "couldn't verify" items | `docs/memo-to-dr-mensah.md`, figures in `results/layer/factor_4/memo_figures.out` | Strong | The readmission recommendation depends on a payer definition I could not see |
| Improvement beyond the brief | 20% | Health monitor inside every refresh; 14 checks; a reproducible demo shows it refusing a broken build with the live layer unchanged; 2.4–6.8 s | `scripts/healthcheck.sh`, `scripts/demo_gate.sh`, `sql/50_health/`, `results/health/`, `docs/improvement.md` | Strong | Thresholds are my own; the monitor sees the layer, not the source system |

## Constraints, and how each was proven

| Constraint | How it held |
|---|---|
| Everything stays on PostgreSQL | One image in `docker-compose.yml`; no other datastore anywhere in the repo |
| Separate schema, existing infrastructure | `reporting` schema in the same instance; no new server |
| Clinical database never touched | Every write in `sql/30_layer/` targets `reporting_build`; clinical is only read. The refresh runs as `reporting_builder`, which cannot write `clinical`; `reporting_reader` cannot read it. Every refresh log ends with that privilege check (`results/refresh/*.log`, ADR-002) |
| Provider department history built in from the start | `dim_provider_department` rebuilt every refresh from encounter observations (ADR-005) |
| Recoverability stated plainly | ADR-005: 14 of 24 months observed, 58.6% of encounters, medium confidence, ten months permanently lost |
| Timings at the default scale and 3× it | 4× and 12×, cold plus median of five warm runs. The default factor is mine, because the program's generator was not supplied (README, "What was provided") |
| Given resources never edited | `git log -- M04_Resources` shows only the "as provided" commit |
| No invented numbers | Every figure in `docs/` cites a file under `results/` |
| Secrets never committed | `.env` is in `.git/info/exclude`; only `.env.example` is tracked |

## Decisions I made without the client

- Factor 4 as the default scale, because it reproduces the brief's half a
  million encounters.
- 02:00 nightly refresh, the quietest hour for bedside systems.
- Rows that end before they start are kept and counted rather than excluded:
  no report uses length of stay, and the readmission flags stop a visit
  matching itself. Excluding them would change numbers for no report's benefit.
- Encounters with an unknown patient are not eligible for readmission, because
  they cannot be linked to the same person.

## What a reviewer is most likely to push on

1. **"Prove the 457 ms."** Run `python scripts/measure.py --label layer_12x
   --database healthtech_x12 --sql-dir sql/40_reports`. The cold run restarts
   the database first.
2. **"Why is 24% wrong?"** 67% of those returns are outpatient follow-ups
   (`results/diagnosis/08_consistency.out`). Both rates are in the report.
3. **"Why not just add an index?"** ADR-002, first alternative: the read load
   remains, writes get slower, there are no summaries, and the brief forbids
   touching the clinical database.
4. **"How do you know the rebuild is correct?"** `./scripts/verify_rebuild.sh`.
5. **"Show me the gate working."** `./scripts/demo_gate.sh healthtech_x4`.
6. **"Why does question 2 still exist if the data is broken?"** The brief asks
   for it; it is built, every row carries the warning, and the source fix is the
   first recommendation.
