# Separate date suggestions: Step 6 saving and testing

Approved scope: inspect existing saving code and complete integration verification.
No staging, commit or push; stop for approval. Baseline 3,476 assertions.

## Inspection and scope decision

Inspected service_date_information, date_selection_persistence, guided Run,
session confirmations, mapping contracts, saved-result retrieval and prior saved
date/calendar tests. The existing saving contract already persists actual edited
component bindings, declared formats, separate receipts, source identity and
immutable run snapshots. Reuse it; no production changes or schema additions.
Suggestion IDs, ranks and sampled evidence cannot override the confirmed draft.

## New integration coverage

tests/testthat/test-component-saving.R exercises real Shiny events and the actual
saver/validation engine. Only background process scheduling is replaced with
synchronous execute_validation_run for deterministic test timing; results and
database writes are real. Initial run: 51 assertions passed, no failures, errors,
warnings or skips. This verifies existing behavior; no artificial red phase or
unnecessary production feature change. Log outside checkout:
tmp/component-saving-initial.log.

- Deliberately swapped day/month roles under duplicate original headers; manual
  year override saved instead of the original suggestion. Both actual receipts,
  fingerprint, exact roles/positions/headers and numeric format are checked.
- No configuration/operation write before both confirmations; repeated Run creates
  one saved revision/run. Reopen restores exact day/month/year choices unconfirmed.
- Later full-to-partial edits preserve the historical full run and saved results.
- Month/year preserves leading-zero year 0001, ignores a hidden stale day and
  saves month precision. All five rows retain independent valid-month/year,
  impossible, incomplete, format-mismatch and missing classifications.
- A 1,000-row full group samples 50 rows, excluding impossible 30/02/2020 at row
  124. Actual validation saves all 1,000 lexical/calendar rows, finding that one
  impossible date and 999 valid dates with exact original strings.
- Actual component receipts with another actor, altered prepared headers or a
  corrupted owned synthetic source are rejected without a new revision/operation.

Fresh read-only review found no Critical or missing-saving issue. The reopening
coverage feedback was treated as required by the exact-role/independent-confirmation
contract: explicit day/month restoration and columns_confirmed FALSE assertions
were added, plus separate no-write counts at each gated click. Final new file has
56 assertions, all passing. Final related suite: **1,029 assertions passed**,
zero failures, errors, warnings or skips, exit 0. Log outside checkout:
tmp/component-saving-focused.log. Final full suite result below.

## Installed package and actual browser

Isolated package installation passed. Installed API smoke saved full and partial
declarations, executed the real workers, checked impossible-full versus valid
month/year, immutable historical results, exact original values and reopen.
Programmatic calls do not invent UI events. Logs outside checkout:
tmp/component-saving-install.log and tmp/component-saving-installed-smoke.log.

Actual browser used synthetic data only in the existing isolated review runtime
%TEMP%/ecodata-component-shiny-step5-review, localhost port 8810. Confirmed and ran
the sampling full-date group; real asynchronous worker completed with two valid
dates, saved at revision 4. Reload retained the saved result and restored fields
1/2/3 as unconfirmed. Then selected/confirmed the linked month/year alternative:
real worker completed with two valid-month/year rows at revision 6, positions 2/3
and no day. Browser warning/error log empty; R app log has normal startup only.

Independent installed-code inspection of the browser repository verified both
completed frozen runs, actual separate receipts, exact full/partial positions and
unchanged source integrity. Initial inspection script used a nonexistent top-level
run version_id; corrected to receipt$table$version_id and reran successfully.
That was a test script field error, not an app change. Both smoke sections exit 0.

Final full suite: **3,532 assertions passed**, zero failures, errors, warnings or
skips; tools/test-step1.R exited 0. Log: tmp/component-saving-full.log.

Git diff --check passed (existing LF/CRLF advisories on two earlier test files
only), index empty, HEAD unchanged at 37f82e024ece2cf2efe4065294eb7b9642bd40b4
on feat/partial-split-dates. Prior approved changes preserved. Production files
remain unchanged throughout Step 6; only new tests and documentation were added.
Nothing staged, committed or pushed. Step 6 complete; await approval.
