# Should any of this move to MongoDB?

**For:** Dr. Efua Mensah, HealthTech Analytics
**Date:** 2 December 2026

Half the team wants to move the data to MongoDB. This answers what a document or
key-value store is genuinely better at, what it would cost here, and why the
reporting layer stays relational.

## What each store is good at

A **document store** keeps a whole record together as one object, with no fixed
columns, so records that differ from each other are cheap. A **key-value store**
looks up one value by one key, very fast, and does nothing else. A **relational
database** keeps records in tables that point at each other, and answers
questions that span several tables by joining them.

The four reports are all cross-table questions: how many visits per specialty
per month, how diagnoses pair with procedures, which patients returned within 30
days of leaving, and how much each specialty collected. Each answer is built from
three to five tables at once.

## Workloads that suit a document store here

- **Clinical notes and letters.** Free text with varying structure, read one
  document at a time. A good fit.
- **Device and monitoring data.** Readings arriving in different shapes, written
  fast, rarely joined. A good fit.
- **Patient-facing app state.** A profile and a session, read and written as one
  object. A good fit, and a key-value store is enough.
- **Reference content** such as order sets or care pathways, which change shape
  by department. A reasonable fit.

## Why the reporting layer stays relational

- **The questions are joins.** A document version would have to copy a visit's
  diagnoses, procedures and bills into the visit document. That is the same
  information stored several times. When a bill is corrected, every copy has to
  be corrected, and nothing enforces that.
- **Two of the four reports are counts of distinct things.** Distinct patients
  per month, and whether a patient returned within 30 days, need to compare rows
  across visits. In a document store that becomes an application-side loop or a
  lookup across documents, which is the slow path.
- **The source has no integrity rules at all.** No foreign keys, no constraints.
  The reporting layer currently compensates for that by validating every build
  against the source before going live. A document store would remove the
  remaining structure without adding any.
- **It is already fast enough.** Under 0.01 to 0.41 seconds at three times
  today's size, on default settings, against a two-second budget
  (`docs/performance.md`). A move would be paid
  for in rewriting and re-validating, not in speed.
- **Growth is 20% a year.** PostgreSQL is not close to struggling at this size;
  the current design was measured at 1.66 million visits, which is roughly next
  year plus a further doubling.

## What would change my mind

- Reports that need to search free text inside clinical notes, ranked by
  relevance. That is a search-engine problem, and a dedicated search index
  beside PostgreSQL is the cheaper answer than moving the warehouse.
- Documents whose shape differs per hospital and changes weekly, where a fixed
  schema becomes a weekly migration.
- Write volumes far beyond clinical traffic, such as continuous device streams,
  which belong in their own store and can feed the reporting layer nightly.

## Recommendation

Keep the reporting layer in PostgreSQL. If the team wants to use a document
store, start with clinical notes and attachments, keep PostgreSQL as the source
of truth, and copy into the document store rather than moving anything out of
it. That gives the team the technology they want for the workload it suits,
without breaking the four reports that leadership now depends on.

## What I couldn't verify

- The volume and shape of clinical notes in the source system. The extract we
  were given does not include them, so the note-storage suggestion is a
  judgement, not a measurement.
- The hospital network's total data growth beyond the stated 20% a year.
- Whether any vendor or payer requires documents to be stored in a particular
  format.
