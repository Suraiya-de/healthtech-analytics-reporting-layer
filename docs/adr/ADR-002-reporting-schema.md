# ADR-002: A reporting schema in the same instance, not a second database

**Status:** Accepted (client decision, Phase 0)

## Context

The brief allows a separate schema or a separate database on existing
infrastructure, and requires that the clinical database is never touched. The
clinical system already suffers when analysts query it, which is why the DBA
blocks access during the day.

## Decision

One new schema, `reporting`, in the same PostgreSQL instance. A dedicated role
`reporting_reader` gets `SELECT` on `reporting` only, and no analyst gets
`SELECT` on `clinical` at all.

In this lab the refresh runs as the database owner, because the container has
one login. Every write in `sql/30_layer/` targets the build schema, never
`clinical`. In production the job should run as its own role with `SELECT` on
`clinical` and ownership of `reporting`, so the database enforces what the
scripts already respect.

## Alternatives considered

- **Add indexes to the clinical tables and keep querying them.** This is the
  proposal half the team favours. It would cut the scan cost of the four
  queries, but the read load that made the DBA block analyst access would
  remain, every index slows clinical writes, and the brief forbids touching the
  clinical database. It also provides none of the monthly summaries and leaves
  the readmission report as a self-join over every discharge.
- **Separate database in the same instance.** Stronger isolation between the two
  schemas, but dimensions would have to be copied across a database boundary,
  and every refresh needs a dump or foreign data wrapper. The isolation is not
  needed: schema permissions already prevent writes, and the reports only read.
- **Separate instance.** Best isolation and the only option that protects the
  clinical server from reporting memory and CPU use. Costs a second server to
  run, back up and monitor, which the brief rules out ("no new products this
  year").
- **Materialised views over `clinical`.** No copy of data, but every refresh
  reads the clinical tables in place, and an index on a materialised view still
  competes with bedside systems for I/O.

## Consequences

Good: analysts query a schema they cannot write to, the clinical schema is only
read during refresh, and one `GRANT` enforces the boundary. Bad: the reporting
job and clinical workload share one instance, so a heavy refresh still costs
I/O; scheduling at night and keeping refresh reads sequential limits that.

## Cost if we are wrong

If refresh load disturbs the clinical system, the layer moves to its own
instance with the same DDL and no redesign. The schema boundary makes that move
mechanical.

## What would make us revisit

Measured refresh I/O affecting clinical response times, or a compliance rule
that forbids co-location.
