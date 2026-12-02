# Self-audit against the rubric

Honest ratings, with the gap named in each case.

| Criterion | Weight | What satisfies it | Evidence | Rating | Remaining gap |
|---|---|---|---|---|---|
| Analyze: data diagnosis | 20% | Source queries timed at both scales; 14 findings ranked by risk with detection queries and raw counts; a "looked wrong, isn't" section clearing six patterns | `results/measurements/baseline_*.csv`, `results/diagnosis/`, `docs/findings.md` | Strong | The outlier check is the weakest: the largest charge was compared to a percentile, not to its own diagnosis |
| Apply/Create: reporting layer | 20% | Layer answers all four questions at 0.001–0.62 s at 1.66M against a 2 s budget; source untouched; refresh rebuilds, validates, checks health and swaps atomically; a fresh database reproduced byte-identical output | `results/measurements/layer_*.csv`, `results/refresh/`, `docs/performance.md` | Strong | Question 2's report is meaningless in this extract and can only be flagged, not fixed |
| Evaluate: reasoning | 20% | Six ADRs each naming a real alternative and its cost; provider history stated as 14 of 24 months at medium confidence; NoSQL memo mapped workload by workload; every client decision recorded | `docs/adr/`, `docs/nosql-memo.md`, `docs/findings.md` (Decisions taken) | Strong | Provider history confidence cannot be validated from this extract; it is inferred from encounter departments |
| Client memo | 20% | One page, no jargon, numbers in her terms, five ordered recommendations with effort, six "couldn't verify" items | `docs/memo-to-dr-mensah.md` | Strong | The readmission recommendation depends on a payer definition I could not see |
| Improvement beyond the brief | 20% | Health monitor built into the refresh, blocks a failing build, 14 checks, demonstrated catching an injected fault, 2.5–8.3 s | `scripts/healthcheck.sh`, `sql/50_health/`, `docs/improvement.md`, `results/health/` | Strong | Thresholds are the project's own; the monitor sees the layer, not the source system |

## Constraints, and how each was proven

| Constraint | How it held |
|---|---|
| Everything stays on PostgreSQL | One image in `docker-compose.yml`; no other datastore anywhere in the repo |
| Separate schema, existing infrastructure | `reporting` schema in the same instance; no new server |
| Clinical database never touched | Every write targets `reporting_build`; clinical is read-only. `reporting_reader` is denied `SELECT` on `clinical` and denied writes (verified) |
| Provider department history built in from the start | `dim_provider_department` rebuilt every refresh from encounter observations |
| Recoverability stated plainly | ADR-005: 58% of the window, 14 of 24 months, medium confidence, ten months permanently lost |
| Given resources never edited | `git log -- M04_Resources` shows only the initial "as provided" commit |
| No invented numbers | Every figure cites a file under `results/` |
| Secrets never committed | `.env` is in `.git/info/exclude`; only `.env.example` is tracked |
| Small commits, no attribution | Sixteen commits, two of which came with the repository; Conventional Commits subjects, no trailers |
| Unmodified provided tests | No test script was supplied; recorded as a missing resource rather than substituted |

## What a reviewer is most likely to push on

1. **"Prove the 615 ms."** Run `python scripts/measure.py --label layer_12x
   --database healthtech_x12 --sql-dir sql/40_reports`. Cold run restarts the
   database first.
2. **"Why is 24% wrong?"** 67% of those returns are outpatient follow-ups.
   `results/diagnosis/08_consistency.out`.
3. **"Why not just add an index?"** ADR-002, first alternative: read load
   remains, writes get slower, no summaries, and the brief forbids touching the
   clinical database.
4. **"How do you know the rebuild is correct?"** The validation checks and 14
   health checks both run before the swap; a fresh database reproduced identical
   output.
5. **"What if your readmission rule is wrong?"** The literal definition is
   reported beside it, so the headline changes without rebuilding.
6. **"Why does question 2 still exist if the data is broken?"** The brief asks
   for it; the report is built, flagged, and the source fix is recommended.
