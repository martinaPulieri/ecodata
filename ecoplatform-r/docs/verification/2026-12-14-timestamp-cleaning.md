# Timestamp and mixed-date cleaning verification — 14 December 2026

Approved behavior: assess mixed full dates/timestamps per saved value; preserve supplied time, fractional digits and zone suffix; trim safe boundary spaces only after a fully valid and unambiguous interpretation; retain ambiguous/invalid values exactly and display excluded issues. Reuse direct Apply and validate, progress below the action, immutable versions, background validation and download without refreshing or changing the selected source/tab.

Implementation:
- Version 2 whole-value parser checks Gregorian date, clock and zone before proposing a correction. Year-first always means YMD; year-last uses a confirmed order or one distinct valid calendar interpretation. No century, missing precision, time or zone is invented.
- Saved lexical assessments and saved calendar failures determine scope. Impossible recognised timestamps appear in exclusions. Exclusions are expanded and paginated; safe boundary whitespace is highlighted in proposals.
- Canonical timestamps use the new pinned date-patterns-1.4 target. Every historical 1.3 pattern is structurally identical as parsed JSON within the new catalogue. Historical catalogue files are retained.
- Exact approved cells alone acquire target recognition. Unselected rows use the pristine original specification, including default descriptor mappings. Century policies remain on original short-year rows and are suppressed for approved four-digit targets. Calendar cache keys include the effective pattern.
- Approval metadata and generated descriptor mapping identities survive derived resources and further rounds. Existing worker, audit, download, source guards and progress machinery are reused.

Review:
- Independent read-only review checked parsing, invalid suffixes, ambiguity, literal time/fraction/zone preservation, scoped target contexts and repeated rounds.
- Its century-policy and NULL-specification findings were corrected; descriptor identity remapping was also covered by repeated-round tests. Follow-up review found no Critical or Important issues.
- Verification uses an isolated source snapshot because another active session edits the shared checkout. The twelve feature files match that snapshot by SHA-256; inventory: tmp/timestamp-cleaning-verified-files.json.

Dataset:
- Read-only original: data_examples/dati-macrozoobenthos-venezia_2011_ERROR.txt, SHA-256 f8159a685f8dd5ffa3ff5d8c4f9f435575ca34f3d263fcca9afdc5779f35dae4.
- 471 rows and 236 columns; confirmed DATA PRELIEVO timestamp field.
- Proposals: row17 loses its leading space while retaining T00:00:00; row21 changes 17/05/2011 to 2011-05-17, with no midnight added.
- Excluded unchanged: row1 February31 timestamp; row9 month17 timestamp. Other valid values are omitted from Cleaning.
- A separate disposable runtime runs at http://127.0.0.1:18977/. Existing user runtimes remain untouched.

Execution evidence:
- tmp/timestamp-cleaning-stable-browser.log: actual browser passed two corrections, two unchanged invalid exclusions, 471-row download, direct Apply, no document reload, stable source selection, background validation and manual Results navigation. Zero JavaScript errors.
- Screenshots inspected: output/timestamp-cleaning-proposals.png, output/timestamp-cleaning-progress.png and output/timestamp-cleaning-complete.png.
- tmp/timestamp-cleaning-stable-regression.log: 656 passed assertions across 18 cleaning/date/calendar/workspace files; one unrelated legacy assertion fails at tests/testthat/test-calendar-saving.R:27 because it expects schema3 while current migrations initialise schema4. Zero errors, warnings or skips. All cleaning files passed, including 62 timestamp assertions.
- The full Venezia regression compared all 471 x 236 parsed cells after applying rows17 and21; every other cell remained identical. Original SHA-256 remained unchanged.
- Saved output copied for download: output/dati-macrozoobenthos-venezia_2011_ERROR_cleaned.txt, 488321 bytes, SHA-256 0820c5a3a6bbf2b07834a44f973aaa5cea3e0e787a9348808e078f72fa253648. Its hash matches the saved cleaned resource.
- Final feature-file SHA-256 comparison matched the isolated tested snapshot. Git whitespace checking and direct checks of untracked feature files passed.

No commit, push or merge was performed. Original user data and existing app runtimes were preserved. The separate review app remains available on port18977.
