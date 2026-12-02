# Calendar Validity Step 4 Shiny Integration

**Goal:** Connect confirmed formats and the approved calendar core to Run
validation, with separate summaries, filters and original-value details in Shiny.

**Inspection:** Both Run entry points submit frozen managed validation requests.
Existing Results reads only persisted lexical row contracts; those deliberately
have calendar_validation FALSE. Step 5 owns durable calendar rules/results.

**Architecture:** Keep managed saved output unchanged in Step 4. Each newly
submitted date run also starts an independent supervised calendar worker, bound
to that run's frozen configuration/source/code hash. Calendar output is held in
the originating Shiny session, explicitly labelled unsaved, and is not attached
to historical saved results. Both Run entry points register the same session
controller. Background table reading and matching never block the UI thread.
Reuse pinned lexical catalogues and repeated-value assessments; bound output by
the submitted budget, discard partial cancellation results, and preserve coverage.
Add classification summaries, filter/pagination, separate format/calendar columns,
precision and explanations. Existing database schema/contracts/readers remain as-is.

**Tech stack:** Existing Shiny, callr, R validation reader/core; no dependencies.

- [x] Failing tests: transient service, both Run entry points, summaries/filtering,
  precision, cancellation/stale delivery, historical isolation and no DB writes.
- [x] Implement session-only service/worker and controller, hook Run handlers,
  add UI controls/guidance while preserving saved lexical interpretation.
- [x] Fresh read-only review; relevant integration/regression tests and package
  installation; browser acceptance on a synthetic dataset.
- [x] Document results and stop for approval. No commit/push or Step 5 work.

Ruling: A session-only calendar layer makes Step 4 functional without silently
performing Step 5. It is labelled as such in Validation and Results. Reloading or
closing the browser discards it; existing saved lexical results remain available.
Workers launch once the tabset is initialised, matching normal Shiny lifecycle.
