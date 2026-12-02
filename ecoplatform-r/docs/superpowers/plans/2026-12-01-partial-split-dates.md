# Partial Separate Date Fields Implementation Plan

Use executing-plans, test-driven-development and verification-before-completion.
Spec: user request to support separate month/year and year-only date fields.

Goal: add explicit Date structure choices for day/month/year, month/year and year
only, alongside existing single fields, and retain supplied precision through
classification, persistence and results. Calendar validation, imputation and
conversion remain out of scope. No commit/push is authorised for this increment.

Work continues in the existing source checkout on feat/partial-split-dates,
created at approved main 731494d without changing the app files at branch switch.

- [x] Add failing lexical, mapping, saved-result and Shiny workflow regressions.
- [x] Add immutable date-patterns-1.3 with exact component-role requirements.
- [x] Generalise split recognition/contracts from column count to named roles;
      distinguish absent precision from missing values in selected components.
- [x] Add selectors, readiness, save/reopen handling and precision display.
- [x] Review attempt and local diff inspection, focused/full tests, isolated package/browser acceptance.
- [x] Document results and stop for review; do not commit or push.

Expected: month=03/year=2020 recognised at month precision; year=2020 recognised
at year precision; missing required month/year incomplete; both missing missing;
year-only blank missing; original strings/zero padding unchanged. Years retain
the existing four-digit partial-date convention. No month/day is invented.
Legacy catalogues and saved results remain unchanged; new guided runs use 1.3.

Review focus: day left blank in selected full split is still incomplete; duplicate
columns rejected; candidate patterns require exact roles; old saved forms reopen
correctly; date/geography co-submission remains compatible; output totals and
source integrity remain consistent across restart.
