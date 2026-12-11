# Date century policy verification

Implemented the approved three policies: Unspecified (default), Fixed century,
and Explicit cutoff. Date format is beside Date field; Century range is beside
Century policy. The form has no Interpretation preview. Controls stack when the
available width cannot accommodate both fields.

Policies are saved per date mapping and frozen into validation runs. Calendar
results retain the original value alongside the interpreted year and policy.
New runs use calendar-rules-1.1; historical calendar-rules-1.0 remains unchanged.
No source values or source datasets are rewritten.

## Feature checks

All 87 century-policy assertions pass. Coverage includes default Unspecified,
fixed 1900/2000 centuries, cutoff boundaries, Gregorian leap-century differences,
calendar prerequisite gates, malformed and incompatible policies, saved-run
immutability, reopening saved settings, per-field policy collection, invalid
cutoff rejection before writes, and preserving invalid/inactive UI drafts.

The independent read-only review found draft reset on field-selection changes
and inconsistent direct-checker applicability validation. Both were reproduced
with failing regressions and fixed before the passing feature run.

Shiny rendering tests verify the paired controls and absence of an Interpretation
preview. A browser screenshot inspection was not completed.

## Installed package

The package installs successfully into the task-specific
`tmp/century-policy-installed-library`. Its smoke check passes for Unspecified,
fixed-century and cutoff evaluation, persisted calendar-rules-1.1 output, exact
cutoff-year results, and byte-for-byte source preservation. This uses synthetic
data and a separate temporary runtime.

## Full regression and affected reruns

All 115 test files were executed against a frozen source copy at
`tmp/century-policy-final-verification/ecoplatform-r`. The initial results exposed
old workflow setup that selected checks after Next, plus a unit-overview case
from an older concurrent implementation.

Seven workflow test files were corrected to select checks before Next, matching
the existing navigation. Assertions were retained, including the assertion that
preparation does not start before Next. Their complete reruns pass 335 assertions:

- test-calendar-shiny.R
- test-datum-registration.R
- test-geography-workflow.R
- test-datum-safety.R
- test-partial-split-dates.R
- test-date-workflow.R
- test-geography-execution.R

The updated concurrent unit-overview Shiny test file was also rerun against the
active checkout and passes all 26 assertions. No unit implementation was changed
by this task.

Replacing the eight initial file results with their passing affected reruns gives:

| Check | Result |
|---|---:|
| Test files executed | 115 |
| Passing assertions | 5,050 |
| Failures | 0 |
| Errors | 0 |
| Warnings | 0 |
| Skips | 0 |

This is a full-suite result with targeted reruns, not a second complete suite
invocation. Detailed evidence, inventory, original worker results, reruns and
the combined result are retained in `tmp/century-policy-regression-2026-12-10`.
`final-summary.txt` and `final-results.rds` are the final evidence; initial logs
are retained for traceability. The 12 date source/layout files were compared
against the frozen copy in `source-manifest.json`.

The active app session was not restarted. Restart Shiny to load the updated
implementation.
