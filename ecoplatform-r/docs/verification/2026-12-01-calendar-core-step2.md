# Calendar validity Step 2 verification

## Authorised scope

The user approved CAL-1.0 Step 1 and authorised Step 2 only. This increment adds
the pure exported `check_date_calendar()` API and its reusable internal checker.
It does not enable calendar assessment in Shiny or existing lexical runners,
change saved-result contracts, implement partial-precision calendar verdicts,
convert source values, or proceed to later steps. No commit or push.

## Behaviour verified

- Confirmed exact format matching precedes all calendar arithmetic. Missing,
  incomplete, unconfirmed, structurally incompatible and mismatched input cannot
  receive a calendar-valid/invalid verdict.
- `30/02/2020` remains format matched and is calendar invalid, with explanation
  `February 2020 has 29 days.` Original strings remain intact.
- Complete single/split dates share Gregorian year/month/day rules, all month
  boundaries, year zero rejection, leading-zero preservation and leap-century
  behaviour (including 1900 versus 2000). Selected order is never retried as a
  different format.
- Two-digit years are not fully assessable without a century policy. Partial
  formats remain lexically matched but calendar assessment is explicitly deferred
  to Step 3; no components are invented.
- Timestamp results identify date-component scope and leave time/timezone
  validity unassessed. Interval endpoints are independent, retain endpoint-specific
  failures and leave ordering unassessed, including reversed valid endpoints.
- Unsupported declarations and malformed arguments fail closed. Existing pinned
  lexical catalogue versions remain usable and unchanged.
- A repository regression verifies existing lexical-only runs still recognise
  both possible/impossible date-shaped values with `calendar_validation = FALSE`,
  do not acquire calendar fields or extra configuration revisions, and preserve
  source integrity. Later integration needs separate approval.

## Evidence

1. Tests were added before the implementation. The initial focused run failed
   because the checker did not exist (`tmp/calendar-core-red.log`, outside the
   checkout).
2. Focused new suite: **186 assertions passed**, zero failures, errors, warnings
   or skips.
3. Selected calendar/date/contract compatibility suite: **548 assertions passed**,
   zero failures, errors, warnings or skips. This includes calendar-core,
   date-coverage, date-engine, date-review, date-workflow, partial-split-dates,
   timestamp-progress, two-digit-years, validation-configuration,
   validation-mappings and validation-results. The new 186 assertions are a
   subset of 548, not an additional count. The unrelated full geographic/linkage
   suite was not rerun for this additive standalone API.
4. Isolated package installation completed successfully, including temporary and
   final load checks. Installed-package smoke checks confirmed impossible dates,
   1900/2000 leap rules, explicit confirmation, original-value preservation and
   partial-precision deferral. No Shiny restart or dataset-wide run was needed.
5. A fresh read-only reviewer found no actionable issue in gating, arithmetic,
   labels, scope, argument boundaries, metadata, exports or documentation.
6. Generated help/export files match the API. `git diff --check` passed.

Application/scientific definitions from earlier increments remain untouched by
this step. The Step 1 document header now records the user's policy approval.
The next action awaits approval for Step 3.
