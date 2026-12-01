# Task 3, Step 5: Shiny Execution and Saved Results

> Execute inline with test-driven-development and verification-before-completion.
> User restriction: no staging, commits or pushes; stop after Step 5 for approval.

**Goal:** Run and retrieve GEO-01 through GEO-09 from Shiny using confirmed groups.
**Architecture:** Add a geography family to the existing supervised worker and
atomic v3 results store. Freeze the small reference manifest at submission;
load/hash large references in the worker, and recheck them before result commit.
**Spec:** approved GEO-1.0 policy and the approved six-step proposal in this chat.
**Stack:** existing R/Shiny, SQLite, sf/s2 and testthat; no new package dependency.

## Constraints and review focus

- Existing linkage/date API defaults and historical results remain compatible.
- No SQLite migration is required: family/record fields already support geography.
- Submitting a run never scans source tables or loads spatial geometry on the UI thread.
- Each row retains nine independent rule outcomes, original values and provenance.
- Geographic summaries are per rule, never sums of overlapping finding populations.
- Missing references limit spatial checks; numeric and independent checks continue.
- Changing references/configuration cannot silently change a queued run's definitions.
- Source/reference races, cancellation and interruption never publish false passes.
- Pagination/filtering/restart/removal browse saved results without rereading sources.
- Calendar validity, corrections, external publication and later stages remain deferred.

## Tasks

- [x] Write failing request/worker/persistence tests and Shiny integration tests.
- [x] Add geography request freezing, worker execution and result adaptation.
- [x] Persist rows/checks/findings atomically using the existing v3 tables.
- [x] Add explicit family/reference selection, geographic summaries/details and provenance.
- [x] Preserve/edit advanced geographic settings through confirmation UI.
- [x] Verify reference/source races, cancelled runs, old results and independent families.
- [x] Review code, run final regression/install/browser/synthetic checks.
- [x] Record evidence and stop for user approval; no repository publication.

## Decisions

- Geography is one explicit family combining coordinate and consistency rules.
  Date-only workflow remains date-only; general Run supports family selection.
- A local reference folder and the manifest snapshot belong to the frozen run.
  Blank/unavailable folders allow coordinate-only results with explicit limitations.
- Large unique-coordinate workloads remain bounded/cancellable background work;
  output quotas are not throughput guarantees.
