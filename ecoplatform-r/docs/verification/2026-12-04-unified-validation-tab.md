# Unified Validation tab verification

User approved the check-selection/progress mockup and requested renaming the former
Missing information tab to Validation. The app now has Data and configuration,
Validation, Results and History. The former separate execution tab is removed.

The existing date_run button remains at the bottom of the information form. Check
families start unchecked; explicit selection is validated before any configuration
write. Only selected-family drafts are collected/saved. Existing declarations and
legacy receipts for unselected families are retained. The geographic reference
setting is available only when geography is selected. Scientific validators,
storage schema and source bytes are unchanged.

Existing worker polling supplies indeterminate real-stage progress on Validation,
including cancellation/recovery. Run tracking binds operation, version and resource
across the submission's own saved-configuration echo. Completed and completed-with-
limitations runs open their exact Results once. Failed/cancelled/interrupted runs,
historical runs and runs from a file left by the user do not trigger navigation.

## Automated checks

New focused tests were observed failing before implementation (6 passing, 5 failing,
2 errors): no explicit-family guard, unselected drafts still collected, no completion
tracking. Initial implementation passed 22 assertions.

Fresh read-only review found one P2 timing gap: current_context aborts during a raw
file switch before the configuration echo, allowing a file round trip to retain an
old navigation watch. Added regression reproduced both failures. The reset now
observes raw input$resource separately from configuration tokens. Expanded new suite:
**28 assertions passed**, including file round trips and own-configuration saves.

Affected regression run: 522 passing, two failures in an old geography-only test
which expected unselected date declarations to be cleared. Updated that scenario to
explicitly select geography and assert preservation of the saved date mappings and
receipts, matching the approved behavior. No production source changed afterward.
Final saved-date/new-workflow rerun: **124 assertions passed**, zero failures,
errors, warnings or skips; exit 0. Together with the other 399 passing assertions
from the affected run, **523 affected assertions pass**. The full scientific suite
was not rerun for this orchestration/UI change.

An existing cross-session progress assertion referenced the label on the removed
duplicate Run button; it now verifies the retained progress bar instead. Its
persistent-validation-review regression passed **34 assertions**, zero failures,
errors, warnings or skips; exit 0. Total affected coverage: **557 passing assertions**
across the affected run and corrected/expanded targeted reruns.

Commands: Rscript --vanilla ../../check-unified-validation.R from ecoplatform-r/,
with ECODATA_TEST_FILTER selecting the affected files, then
^(unified-validation|saved-date-confirmations)$, then ^persistent-validation-review$.
Existing ECODATA_R_LIBRARY/R_LIBS_USER used; no dependencies installed.
Logs outside checkout: tmp/unified-validation-red.log,
tmp/unified-validation-green.log, tmp/unified-validation-review-red.log,
tmp/unified-validation-related-final.log, tmp/unified-validation-saved-final.log,
tmp/unified-validation-persistent-final.log.

## Actual browser

Used synthetic validation-demo.csv in a separate local runtime:
%TEMP%/ecodata-unified-validation-20261204, port 8830. Confirmed one Validation tab,
three unchecked families, an empty-selection error before submission, date-field
and format selection, dates-only execution despite suggested geographic fields,
queued/running progress with the original disabled Run button and Cancel run, then
automatic Results selection. Saved run used revision 3 and contained exactly one
valid date and one impossible date; original values 2020-02-29 and 2020-02-30 were
retained. No linkage/geographic outcomes were included. Browser warnings/errors
empty; R log normal startup/listening only.

Main user app restarted at localhost:8797 with existing runtime and references.
Read-only browser confirmed exactly one Validation tab and unchecked families;
no real-data save/validation was submitted. Earlier workspace-control changes
remain present. No staging, commit or push.
Final git diff --check passed (LF/CRLF normalization advisories only).

## Publication verification

The user subsequently authorised committing and pushing both approved UI changes
to GitHub. Before publication, the complete regression suite was rerun on the
combined source: **3,473 assertions passed**, zero failures, errors, warnings or
skips. Rscript --vanilla tools/test-step1.R exited 0; log outside checkout:
tmp/shiny-ui-publication-full.log. No source/rule edits during the run. Publication
includes only application source, tests and documentation; runtime data, original
datasets, local libraries, logs and browser mockups stay outside the commit.
