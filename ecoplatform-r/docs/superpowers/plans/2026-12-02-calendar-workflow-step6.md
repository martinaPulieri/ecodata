# Calendar validity Step 6: complete workflow verification

**Goal:** Verify agreement from confirmed formats through calendar core, managed
execution, saved payload/SQL summaries and Shiny; report tests and show the app.

**Authority:** User approved Steps 1–5 and authorised Step 6. CAL-1.0 remains the
scientific policy. No commit/push and no later work without approval.

**Inspection:** The core, scoped lexical rows, managed calendar family, atomic
SQLite finalisation and saved Shiny views are implemented. Existing tests cover
individual layers, both Run buttons, cancellation, rollback and historical runs.
The remaining acceptance gap is cross-layer reconciliation for multiple date
groups in the same source, including different supplied precision and deferred
timestamp/interval dimensions, and reproducibility across a queued configuration
edit and repeated execution.

**Ruling:** Step 6 is verification of the approved calendar workflow. Add focused
acceptance tests and evidence; change production behavior only if those tests
reproduce a defect within CAL-1.0. No new formats, date conversion, interval-order
rules, timezone rules or Harmonisation work.

- [x] Add mixed-source acceptance with literal expected classifications for
  eight mapped groups; reconcile core, payload, SQL rows, counts and source bytes.
- [x] Verify a submitted run keeps its formats after a newer configuration is
  saved, repeated runs agree, and a fresh Shiny session uses exact saved records.
- [x] Run focused acceptance and full regression suite; verify installed real
  background worker; obtain read-only review and resolve actionable findings.
- [x] Run browser acceptance, including format confirmation, Run/progress,
  saved results/filtering and persistence; record tests, then show the implemented
  platform in a visible browser with the results ready for review.
- [x] Document actual results and preserve HEAD; no commit/push, stop for approval.
