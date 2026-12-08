# Superseded UI cleanup verification

Approved cleanup based on main 0aa474311f2960cb1c901315111614c577519b4d, performed
on feat/cleanup-superseded-ui. Changes are local and uncommitted for user review.

## Removed and simplified

- Removed mod_scientific_duplicates.R and the taxon-specific range UI module.
- Removed the legacy-editor injection argument from workspace_server and its Rd.
- Removed the unused validation_run and validation_review handlers and their
  dedicated request state. The guided date_run path remains the single UI Run.
- Removed the clarify_load manual-scan fallback and its old button.
- Removed the unrendered refresh event and workspace_version_choices helper.
  Actual PRAGMA data_version polling and initial-configuration handling remain.
- The Duplicate check checkbox now selects only duplicates; callers of the legacy
  execution API can still explicitly select scientific_duplicates.
- Removed two superseded demo scripts, replaced by manual-user-duplicates.R.
- Renamed the active duplicate_panel and duplicate_information bindings so the
  current editor no longer depends on names belonging to the retired editor.

Production R code is approximately 400 lines smaller after helper extraction.

## Shared code and compatibility retained

- duplicate_comparison_helpers.R holds the generic reading-context hash and
  positional range selection. The hash uses exactly the original parser,
  header-present and record-separator fields in the same order.
- duplicate_result_helpers.R holds column/member formatting and precision labels
  used by current and historical findings, retaining full saved evidence and
  bounded display notices.
- validation_duplicate_summaries.R retains the scientific summary schema used
  when reading historical results.
- Scientific, exact, copied-content, wide-abundance and sample-content execution
  APIs, immutable receipts, rule catalogues and historical result readers remain.
- save_date_declarations(scientific_draft=...) remains supported for API callers.

## Tests and documentation

Tests that invoked invisible controls were migrated to the current guided Run
or API-created historical-result fixtures. Current source/request guards,
duplicate submission prevention, cancellation, pagination, script escaping,
parser/linkage approval and distinct-replica behavior remain covered. Former
refresh tests now change the database through another connection and advance
the real polling clock rather than triggering a removed event.

Final focused suite: 123 assertions passed, zero failures, errors, warnings or
skips. The earlier broad UI suite passed all but three obsolete manual-refresh
assumptions; those were replaced with external-connection polling assertions and
passed in the focused suite. Full source suite: 4,295 assertions passed, zero
failures, errors, warnings or skips. The lower count than the pre-cleanup suite
reflects removal of tests for retired controls; retained behavior is tested via
the current guided UI, legacy API and historical-reader paths.

The installed package build/check and actual background worker passed. The
existing non-ASCII portability warning remains; no new package issue appeared.
The replacement six-row demo completed: repeated IDs 1 group/2 rows; sample
context 2 groups/5 rows; all except ID 2 groups/4 rows; entire row 1 group/2 rows;
five unique matching rows across overlapping comparisons.

Ten superseded interface guides are preserved under docs/history/user-guides.
Original links now lead to current instructions or an explicit historical guide.
Current clarification, calendar, separate-date and duplicate instructions match
the single selected-check flow. Design plans and verification history remain.

Independent read-only review found no significant production regression.
Reported line-ending/EOF hygiene was corrected; git diff --check passes.
All 66 checked Markdown links in the changed/current and archived guides resolve.

## Browser and source preservation

Restarted the idle existing app on port 8801. Verified:

- Next opens Validation without requesting information for unselected checks.
- Selecting Duplicate check prepares its current editor; no old scientific
  editor/panel remains, and only workspace-date_run_button submits validation.
- Existing 235-column settings were restored; Add/Remove changed drafts only.
- Previous saved results still displayed rows 468/469/470 and original IDs.
- Reran the same saved comparison against dati-macrozoobenthos-venezia_2011_ERROR.txt:
  471 assessed rows, one matching group, three affected rows, zero omissions.
- Completed run operation_72133a59a4ee69bf57b8292078419bc3 opened Results and
  retained IDs 468, 468 and 469 for rows 468, 469 and 470 respectively.
- Backend verification confirmed unchanged registered source bytes, identical
  compared-table settings before/after, and duplicates as the only submitted family.

The browser exercise appended preview/configuration revisions 4 and 5, preserving
all earlier revisions. No source records were edited, deleted or merged.

## Publication

After reviewing these results, the user explicitly approved committing, pushing
and merging the cleanup into GitHub main. The published application code is the
same code verified by the 4,295-assertion full suite, installed worker and browser
checks. Only this publication note was added after verification.
