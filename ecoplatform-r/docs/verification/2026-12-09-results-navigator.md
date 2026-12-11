# Results navigator verification — 2026-12-09

Implemented the user-approved Check navigator: compact run overview, selected-check record cards, independently accessible date-format and calendar-validity views, and preserved all-findings and coverage views. Existing full tables, original values, rule evidence, summaries, filters, pagination and provenance remain available.

## Automated checks

The focused navigator and existing calendar, validation, duplicate and text-structure Shiny tests passed. New tests cover family navigation, completed/failed/incomplete states, escaped source markup, preservation of every table field, pagination and queued/completed duplicate-family aggregation. The aggregation regression was observed failing before the fix and passing afterward.

The complete suite passed in `tmp/results-ui-verification/ecoplatform-r` at the workspace root:

- 99 test files.
- 4,498 passed assertions.
- 0 failures, errors, warnings or skips.

Detailed evidence is in workspace `tmp/results-ui-regression-2026-12-09/summary.txt`, the test inventory and four worker logs/RDS files. `git diff --check` passed.

## Browser checks

Used the actual Shiny application with a disposable six-row, multi-check CSV. Confirmed check switching, calendar impossible-date filtering, original date values and explanations, expansion of every calendar evidence field, critical-finding filtering, and access to the retained full record table.

At a 390px viewport, document width was 375px with no horizontal page overflow. Restored the default viewport afterward. Screenshot: workspace `output/results-check-navigator-implemented.jpg`. The preview is served at `http://127.0.0.1:38919`.

## Review and scope

An independent read-only review found one queued/completed combined-duplicate status bug. It was reproduced, regression-tested, fixed and re-reviewed. No other actionable issue remained. The review confirmed queued cancellation already updates each family's progress and needs no presentation override.

The source checkout contains concurrent unit-vocabulary work. A separate stable copy was necessary because changing application source during validation correctly invalidates its frozen code hash. The full suite used that copy. Results implementation files, tests and Results-tab markup were confirmed identical to the active checkout; later unrelated unit changes are outside this verification snapshot. No user source data was modified. Changes remain uncommitted in the existing feature checkout.
