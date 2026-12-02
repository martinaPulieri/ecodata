# Larger Dataset Validation Implementation Plan

**Goal:** Validate the 32,308-row monitoring dataset and larger inputs, and skip
country/locality comparisons when the corresponding source information is absent.

**Architecture:** Keep the existing immutable source/configuration and atomic
result contracts. Raise the default output budget from 25,000 to 100,000 records
per family (an explicit caller budget remains binding, upper bound one million).
Evaluate in batches of 1,000 with progress and cooperative cancellation; append
normalised records in bounded batches within the existing atomic transaction.
The reader and scientific result objects remain bounded in-memory; this change
does not claim unlimited streaming. Reuse repeated coordinate assessments without
reusing row identities. Missing country/locality is not a failed prerequisite.

**Tech stack:** R, Shiny, DBI/SQLite, existing geographic validators.

User authorised adaptation after the diagnosed row-limit failure. Continue inline
with executing-plans and TDD; preserve existing partial-date work. No commits,
pushes, source-dataset edits or changes to calendar validity/Harmonisation.

- [x] Add failing tests for default budget, >25,000-row date/coordinate processing,
  batch progress/cancellation, bounded persistence, absent/blank optional places.
- [x] Implement shared batch policy, larger defaults, date/coordinate/geography
  batching and background progress; retain explicit quotas and source integrity.
- [x] Ensure absent country/locality short-circuit before reference/coordinate
  prerequisites, including projected coordinates and empty mapped values.
- [x] Verify focused and full regressions; exercise the supplied dataset in an
  isolated runtime; install package and refresh local Shiny preview.
- [x] Review complete diff and document outcomes/limits; stop without commit/push.

Ruling: 100,000 is a conservative default rather than removing all limits, since
the public API returns full scientific row objects. Batches reduce transient work
and database append sizes, but do not make those return values constant-memory.
