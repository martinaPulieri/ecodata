# Results three-column table verification — 2026-12-09

Implemented the approved checks sidebar and primary table with exactly three columns: Error name, Value with error, Explanation. Only Rows per page and Page appear above it. All checks combines saved findings with adverse calendar/date classifications; selecting a check scopes the same table.

## Preservation

The new query reads saved SQLite output only and performs SQL pagination. It excludes successful classifications from the issue table, removes only equivalent duplicated lexical/calendar issues in the combined view, and preserves individual date-format views. It does not change validation rules, saved results or original values.

Each issue retains source identity, original values and explanation. Rule & evidence exposes binding information and the complete saved record. Unit/QUDT rows retain named fields, original measurement examples, custom annotations and restricted QUDT definition links. Original full result tables, successful classifications, calendar policy, check coverage, run summaries and provenance remain available in expandable sections. Existing legacy reactive queries remain compatible.

## Automated verification

The full project suite completed in the stable verification copy at workspace `tmp/results-table-verification/ecoplatform-r`:

- 103 test files.
- 4,635 passed assertions.
- Zero failures, errors, warnings or skips.

Evidence: workspace `tmp/results-table-regression-2026-12-09/summary.txt`, test inventory and four worker logs/RDS files.

After the full-suite copy was created, the final renderer gained readable text for geographic reason codes. The unchanged original codes remain in complete saved evidence. This final presentation version passed the focused `results-error-table` tests in stable `tmp/results-table-preview/ecoplatform-r`: 37 assertions, zero failures/errors/warnings/skips. This follow-up covers the final wording as well as pagination, exact column headers, escaping, complete evidence, saved unit findings, Shiny selection and core-linkage source identity. The full suite above ran before that wording-only follow-up.

Independent review found two defects: R partial matching confused mapping_id with a mapping object, and the extension mapping binding could override a core finding's explicit source identity. Both were reproduced with real saved records, regression-tested, fixed and re-reviewed. No further actionable issue remained. `git diff --check` passed.

## Browser verification

Inspected the actual Shiny application using a disposable six-row, multi-check CSV. Confirmed:

- All checks displays seven saved issues in one three-column table.
- The only primary controls are Rows per page and Page.
- Page size 5 and page 2 display the remaining two issues; selecting Calendar validity resets to page 1 and displays its three adverse classifications.
- Rule & evidence and Complete saved record expose the saved format, original values, rule versions, mapping and assessment evidence.
- The final renderer shows readable coordinate explanations.
- At 390px viewport width, document width is 375px and the 540px table scrolls within its own 286px container. The page has no horizontal overflow. Default viewport restored afterward.

Final screenshot: workspace `output/results-three-column-table-implemented.jpg`. Live final preview: `http://127.0.0.1:38921`. It browses the same saved synthetic run through the final renderer, also exercising historical result retrieval after presentation-code changes.

## Scope

The active checkout contains concurrent unit-pairing work. Stable copies prevented unrelated source edits from invalidating frozen validation code hashes during verification. The final Results-tab markup and renderer were confirmed identical between the active checkout and final preview. Later unrelated unit changes are outside the full-suite snapshot. No user source data was modified. Changes remain uncommitted; no merge or push was requested.
