# ADR-002: A reporting schema in the same instance, not a second database

**Status:** Accepted (client decision, Phase 0)

## Context

The brief allows a separate schema or a separate database on existing
infrastructure, and requires that the clinical database is never touched. The
clinical system already suffers when analysts query it, which is why the DBA
blocks access during the day.

## Decision

One new schema, `reporting`, in the same PostgreSQL instance, with two roles
created once per database by `scripts/setup_roles.sh` (`sql/30_layer/00_role.sql`):

- `reporting_builder` runs the refresh. It has `SELECT` on `clinical`, owns
  `reporting_build` and `reporting`, and has no write privilege on `clinical`,
  so the database enforces what the scripts already respect.
- `reporting_reader` gets `SELECT` on `reporting` only. No analyst gets
  `SELECT` on `clinical` at all.

Both are group roles without a login. A person or the scheduler gets a login
role of their own and is made a member (`GRANT reporting_reader TO analyst`),
with the password set from the team's secrets store. In this lab the container
has one admin login, so `refresh.sh` connects with it and switches to
`reporting_builder` for the session. Every refresh log ends with the privilege
check `f|f|t`: the builder cannot write `clinical`, the reader cannot read
`clinical`, the reader can read `reporting`.

**Amendment.** The first version ran the refresh as the database owner and
recorded that as a limitation. The builder role replaced it after review.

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
