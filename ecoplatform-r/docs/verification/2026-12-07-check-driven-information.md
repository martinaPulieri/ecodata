# Check-driven information verification

## Browser checks

Verified the running local app at http://127.0.0.1:8799/ with the registered
Groundwater_Copepod_Trait_error.txt (317 rows, 34 columns).

- Save preview, then Next: Validation opens with no selected checks, no information
  worker/progress indicator, and no date, geographic or duplicate field controls.
- Geography alone: source preparation completes and only geographic fields appear.
- Switch to Duplicate check: geographic fields hide; duplicate settings appear
  without date-format detection. Prepared source tables are reused.
- Add dates: date preparation runs and date fields/formats appear. Selecting
  eventDate produces the expected mixed/unsupported-format explanation for this
  deliberately erroneous file.
- Add structure, hide dates, then select dates again: the date column and manually
  selected format remain in place. Deselected sections are hidden.
- Deselect dates and structure, confirm existing duplicate settings and Run:
  only duplicates and scientific_duplicates are submitted. Results retain all
  five matching groups (10 unique rows), including the copied rows with changed IDs.

Saved browser run: operation_965761099a55bcd4fa9dc2a813b5f015.
Configuration: config_ae5f0d440a04dc935335f7ea58eef792 (revision 5).
Version: version_50648dbb51afb6b6cdd9f56ecc1660a3.
Read-only repository inspection confirms no date mappings or geographic mappings
were saved by the duplicate-only run. It completed with the existing scientific
limitation: no individual observation unit is confirmed for differing measurements.

## Automated and installed checks

- Final targeted suite: 275 assertions passed, no failures/errors/warnings/skips.
- New check-driven suite: 71 assertions covering navigation, selection races,
  canceled/stale workers, cached source integrity, preservation of date drafts,
  scope changes and repeated selected-only submissions.
- Installed package build/check: syntax, code analysis, documentation and loading
  checks pass. The existing non-ASCII portability warning in seven R files remains.
- Actual installed background workers independently verified geography-only source
  preparation, dates-only enrichment, linkage-only enrichment, and structure-only
  validation without unintended configuration or operation writes.
- Independent review findings were corrected: separate form/submission identities,
  persistent controls, and reuse of verified source tables. Follow-up review found
  no additional significant issue.

Full suite: **4,182 assertions passed**, zero failures, errors, warnings or skips.
Browser testing also exposed a blank startup notice when the empty-selection
observer requested context before a file/configuration was available. A new
three-assertion test reproduced the notice; moving the empty-selection guard
before context resolution fixed it. The final 275-assertion focused suite and
clean browser restart verify that adjustment after the full suite. Independent
follow-up review found no significant issue in the guard move.

No source records were edited during implementation.

## Pre-merge verification

Following the user's explicit request to commit, push and merge into GitHub main,
the complete final suite was run again: **4,185 assertions passed**, zero failures,
errors, warnings or skips. The installed package build/check and actual background
worker checks were also repeated successfully, with only the existing non-ASCII
portability warning. GitHub main was fetched and confirmed unchanged from the
feature branch's starting commit before integration.
