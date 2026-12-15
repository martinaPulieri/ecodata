# Report findings, unit associations and affected rows

Implemented the approved readable report tables in the shared HTML, PDF and Word
document generator. Every saved finding and applied correction is included in the
body; the former ten-record limit is removed. Findings retain baseline/current
context, exact logical data-row locations, fields, evidence and explanations.
Absence from a new assessment is never equated with a proven resolution.

Unit associations use the exact saved configuration and integrity-checked source
reading, without running vocabulary checks or transforming source values. All
expressions keep their own measurement and row scopes. Missing, unknown,
unconfirmed, stale, unavailable and limited sources remain explicit. Appendix E
retains full declarations and row evidence. Reporting submits no operations.

Cleaning tables identify each action type and original/replacement value, with
affected-row lists per table and distinct-row counts across rounds. Word tables
use shaded repeating headers, cell padding and explicit native cantSplit row
properties. JSON appendices use plain fenced text and separate mapping blocks to
avoid Chromium's blank-page fragmentation of long highlighted spans.

Verification: the complete report suite passed 92 assertions with zero failures,
errors or test warnings. After adding explicit Word row properties, the export
suite passed 28 assertions (including row-property and file-only ZIP assertions). Existing
pending/cancelled assessments, branching, multi-round row deduplication, source
escaping and actual HTML/PDF/DOCX conversions remain covered. New tests cover
per-expression unit rows, blank and unknown units, inline field-specific units,
inclusive row scopes, integrity failure, unchanged operation counts, every saved
finding and changes beyond ten rows, and cell locators containing column suffixes.

Actual examples are under workspace output/cleaning-report-v2. Synthetic data only:
three cleaning rounds, five changed cells, three affected rows (1, 2 and 4),
12 baseline issues and five current issues. Associations include mm, cm, missing
body-length units, header g and unknown depth units. PDF/Word pages were rendered
for visual review; exported HTML and Word content and PDF text were checked.
The final PDF has 14 pages, with nonempty text on every page; technical appendices
retain the complete audit. No original research dataset was used for the example.
