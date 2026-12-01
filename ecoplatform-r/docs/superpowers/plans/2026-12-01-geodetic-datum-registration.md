# Geodetic Datum Registration Implementation Plan

Use executing-plans, test-driven-development and verification-before-completion.
Spec: user-approved `outputs/geodetic-datum-validation-mockup.html` and the
1 December 2026 instruction. No staging, commits, pushes or subsequent work.

Goal: register geographic/projected fields and a suggested Geodetic Datum,
submit geographic and selected date checks with one Run validation action, show
progress and country/locality explanations. Source values remain unchanged.

Architecture: retain the existing immutable configuration, supervised worker and
SQLite v3 results pipeline. Add a versioned datum catalogue and optional locality
assessment. Same-system local reference geometry may be used without converting
dataset coordinates. Missing/incompatible references remain explicit limitations.
Darwin Core mapping and all coordinate conversion remain in Harmonisation.

- [x] Test and implement datum catalogue/suggestions, projected numeric checks and locality bindings.
- [x] Test and implement same-system reference locality/country screening and saved results.
- [x] Test and implement the simplified form and shared Run validation/progress flow.
- [x] Fresh review, focused/full regression, isolated install and real browser acceptance.
- [x] Document results and stop for approval.

Review focus: no inference from coordinate magnitudes; optional fields stay absent
when editing; changed drafts cannot alter queued runs; duplicate locality names
must stay ambiguous; wrong CRS/units, invalid geometry and changed reference files
cannot pass; geographic/date selections coexist; no double submissions or
partial scientific results after cancellation.

Ledger: existing feature checkout retains approved uncommitted Steps 2–6. User
has approved this implementation; further design approval is not needed.
Ruling: retain internal provenance automatically on Run rather than requiring
evidence text/checkboxes. Running records the displayed selections explicitly.
Cost if wrong: operator selections still require scientific review.
Ruling: locality reference acquisition is not implicit authorization to download
or invent boundaries. Optional verified same-system boundaries are supported;
unavailable references report not_evaluated. Cost: datasets may have limited
spatial coverage until suitable references are supplied.

Final review: reproduced and fixed historical/overlapping country false passes,
archive-table draft loss, explicit datum aliases/conflicts, saved environment
loss and reference invalidation across unrelated EPSG systems. Projected country
checks require a compatible disputed mask. Projected diagnostic component names
also remain X/Y. Focused post-review checks: 57 passed, zero warnings/errors.
Browser acceptance of the supplied CSV registered 42 projected rows without
evidence fields or a separate save, and displayed original decimal-comma strings
and explicit unavailable-locality coverage. Browser review additionally found
obsolete date-only/nine-rule captions; tests reproduced both and corrections
were made before the final verification run.

Completion: final full regression 1,762 passed, zero failures/errors/warnings/
skips. This includes a final RED-to-GREEN reference dependency regression for
surrounding whitespace in per-record datum values, preserving original text.
Final isolated installation and installed-package worker/reopen acceptance passed.
Actual CSV browser results: 42 unconverted projected rows, ten rule summaries,
explicit missing-locality-reference limitations and matching original source
hash. Review app remains at localhost:8792 in a separate temporary workspace.
No schema migration, new dependency, staging, commit or push. Stop for approval.
