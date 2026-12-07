# Optional time component for scientific duplicates

Authority: user asked to add time as a duplicate comparison component. This is
an extension of the approved within-table scientific comparison, preserving all
existing uncommitted work. No source changes, commit or push.

Decision: an optional time role for every profile, with one or more source columns
for time or split hour/minute/second components. It contributes to observation
context exactly like other selected fields. Blank selected times are insufficient;
unselected times do not affect date-only results. No parsing, time-zone conversion,
format normalisation, automatic field selection or invented times.

A combined timestamp is selected once under date; selecting the same column
again under time remains invalid. Changing time selections invalidates approval.
Time positions/original text persist with the frozen comparison and are displayed
using existing generic evidence. New catalogue 1.1 records the optional role;
catalogue 1.0 remains available for historical snapshots.

Tasks:
- [x] TDD time grouping for all profiles, split fields, missing values, exact
  spellings/time zones, confirmation freshness, persistence and saved UI defaults.
- [x] Add role/UI selector, approval binding, compatible catalogue 1.1 and help.
- [x] Focused/full regression, package build/check without repeating the full
  installed suite, installed-package real-worker smoke and review.
- [x] Refresh the running app; optional control and saved defaults verified by
  Shiny module tests. Existing uploaded-data selection restored without saves.

Final evidence: 46 time-specific assertions and 3,986 full-suite assertions
passed, zero failures/errors/warnings/skips. Package build/code/help check and
installed real-worker smoke passed, retaining the existing non-ASCII portability
warning. Independent review found no important issues. No commit/push.
