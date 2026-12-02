# Calendar validity, Step 1: classification policy

Date: 1 December 2026. Policy identifier: CAL-1.0.

Status: Steps 1–5 approved by the user. Step 6, complete workflow verification, is
authorised with a stop for approval before further work. The Step 1 change was documentation only;
implementation and verification of subsequent steps are recorded separately.
Step 4 exposed session-only calendar assessments; Step 5 replaces that temporary
path with managed, durable calendar results. No commit or push is authorised.

## 1. Purpose and boundaries

After the user confirms a date format, distinguish missing values, incomplete
component groups, values that do not match that format, and values that match
the format but cannot exist in the declared calendar. Preserve source strings
and their supplied precision throughout assessment.

Format conformity and calendar validity are separate facts. For example,
`30/02/2020` matches confirmed `DD/MM/YYYY` but is an impossible calendar date.
An impossible date must retain its successful format result and confirmed format.

This policy covers supported single-field dates, separate component fields,
month/year dates and year-only dates. For supported timestamps and intervals,
it covers their calendar-date components only. It does not assess time-of-day,
timezone correctness, interval ordering, ecological plausibility, dates relative
to today, historical calendar adoption, or consistency between different fields.
Darwin Core mapping, source-value conversion and corrections remain in
Harmonisation or a separately approved future step.

## 2. Interpretation and prerequisites

- Use the exact confirmed date format and field-role assignments. Do not retry
  other formats to rescue a mismatch, guess a locale, or infer order per row.
- Source version, resource/member, table, column positions, original headers,
  confirmed roles and configuration revision identify each assessment.
- Separate component roles follow their names, regardless of physical order.
- A missing required column assignment is a configuration prerequisite failure;
  it is not an incomplete source row. An incomplete row requires usable selected
  columns with some, but not all, required values blank.
- With usable source and field assignments, missingness can be identified before
  format confirmation. Nonblank values without a confirmed format receive no
  calendar verdict. Existing ambiguous recognition must not be resolved by
  choosing whichever interpretation produces a possible date.
- Temporary extraction of numeric components is permitted for checking. It must
  not rewrite values, assemble a replacement date, apply a century pivot, add
  missing components, or accept a parser's rollover as proof of validity.

## 3. Missing-value policy

The initial policy retains existing date missingness:

| Source content | Interpretation |
|---|---|
| Empty or Unicode-whitespace-only decoded string | Missing; preserve exact original text. |
| Literal `NA`, `NULL`, `NaN`, `-999`, or similar strings | Ordinary nonmissing text; assess against the confirmed format. No inferred missing markers. |
| Numeric-looking zero, including `0`, `00` or `0000` | Nonmissing; format and calendar rules determine the outcome. |
| Nonblank text with outer whitespace | Preserve the text; the current full-string format rule applies without trimming. |

No additional date missing-marker UI or implicit coercion is introduced by this
policy. Any future configurable missing-marker policy requires explicit approval.

For a selected component group, all required values blank means **Missing**;
some blank means **Incomplete**. For month/year, only month and year are required.
For year only, a blank year is Missing and can never be Incomplete. Absence of
a day column in an explicitly selected month/year structure is not an error.

## 4. Separate result dimensions and precedence

These are policy labels for future contracts; no current status enumeration or
catalogue is changed in Step 1.

Format outcomes: `missing`, `incomplete`, `mismatch`, `matched`, `not_assessed`.
Calendar outcomes: `not_assessed`, `valid`, `invalid`, `not_fully_assessable`.
Precision is recorded independently as day, month or year. Timestamp and interval
containers also retain their identity and, for intervals, their endpoint results.

For each usable mapped source row, apply this precedence:

| Condition | Format outcome | Calendar outcome | Main displayed classification |
|---|---|---|---|
| All required values blank | missing | not_assessed | Missing |
| Some required separate components blank | incomplete | not_assessed | Incomplete |
| Nonblank values but format not confirmed or other execution prerequisite absent | not_assessed | not_assessed | Not assessed, with reason |
| Values fail the confirmed lexical pattern | mismatch | not_assessed | Format mismatch |
| Format matches but a two-digit year has no approved century policy | matched | not_fully_assessable | Not fully assessable: century unspecified |
| Format matches and the represented calendar components are impossible | matched | invalid | Impossible date, with component-level reason |
| Format matches and all supplied calendar components are valid | matched | valid | Valid date, Valid month/year, or Valid year |

Incomplete rows do not receive a calendar verdict even if a supplied component
also appears impossible. Calendar checks do not run on format mismatches.
An unsupported or unresolved format is not evidence of an impossible date.

Technical failures, unreadable sources, stale configurations, integrity failures,
quotas and cancellation remain execution/coverage outcomes. They must not be
reported as source format mismatches or impossible dates. Cancelled or unprocessed
rows must not contribute to valid or invalid calendar counts.

## 5. Calendar rules and partial precision

The initial calendar is the proleptic Gregorian calendar: use Gregorian rules
uniformly for supported years, without inferring the historical local calendar.
This is an explicit application policy, not a claim about historical recording
practice.

- Four-digit years must represent integers from 1 through 9999 inclusive.
  `0000` is impossible; `0001` is supported and its original zeros are retained.
- Months must be integers from 1 through 12 inclusive.
- Days must be integers from 1 through 31 and must not exceed the actual length
  of the supplied month in the supplied year.
- April, June, September and November have 30 days. February has 28 days, or 29
  in a leap year; the other months have 31 days.
- A year is a leap year when divisible by 4, except century years must also be
  divisible by 400. Thus 1900 is not a leap year and 2000 is a leap year.
- A valid full date requires all year, month and day checks to pass.
- A valid month/year requires only its year and month checks to pass. It must
  never acquire an assumed day such as the first or last day of the month.
- A valid year requires only its year check to pass. It must never acquire an
  assumed month or day.
- Retain existing confirmed format widths and separators. Calendar checking does
  not broaden which strings qualify as format matches.

Initial two-digit-year policy: retain successful format recognition but do not
assign a calendar-valid or calendar-invalid verdict until a century policy is
approved. Do not silently interpret `00` as either 1900 or 2000, or expand any
other two-digit year. This initial exclusion applies consistently to confirmed
`DD/MM/YY` and `MM/DD/YY` patterns.

For invalid components, report reproducible reasons in year/month/day order:
year out of range, month out of range, day out of range, and day exceeding the
month's length. Month-length checks require a usable in-range year and month;
never invent dependent explanations when those prerequisites fail.

## 6. Timestamp and interval scope

- Apply the same Gregorian rules to the date portion of a supported timestamp.
  A successful result must say its calendar date is valid, not that the whole
  timestamp is valid. For example, an invalid hour is outside this policy and
  must not be hidden behind a claim of timestamp validity.
- Assess both calendar-date endpoints of a supported interval independently.
  Any invalid endpoint makes the interval's calendar-date assessment invalid;
  retain which endpoint failed and its original value. Both endpoints must be
  calendar-valid before the interval's calendar-date components can be labelled
  valid.
- An interval whose endpoints are calendar-valid but reversed is not an
  impossible-date finding under this policy. Ordering remains explicitly
  unassessed. Do not present calendar checking as a complete interval assessment.

## 7. Examples for implementation acceptance

Unless stated otherwise, the confirmed format is `DD/MM/YYYY`.

| Original value or selected components | Expected classification | Explanation |
|---|---|---|
| Empty string, or whitespace only | Missing | Calendar assessment not run. |
| `NA` | Format mismatch | Literal text is nonmissing under this policy. |
| `2020-02-29` | Format mismatch | Does not match the confirmed separators/order. |
| ` 29/02/2020 ` | Format mismatch | Nonblank outer whitespace is not removed. |
| `30/02/2020` | Impossible date | Format matched; February 2020 has 29 days. |
| `29/02/2019` | Impossible date | Format matched; February 2019 has 28 days. |
| `29/02/2020` | Valid date | Leap-year date. |
| `29/02/1900` | Impossible date | Century year not divisible by 400. |
| `29/02/2000` | Valid date | Century year divisible by 400. |
| `31/04/2020` | Impossible date | April has 30 days. |
| `00/01/2020` | Impossible date | Day must be at least 1. |
| `01/13/2020` | Impossible date | Month exceeds 12. |
| `01/01/0000` | Impossible date | Year zero is outside the policy. |
| `01/01/0001` | Valid date | Supported year; original zeros retained. |
| Separate day=`30`, month=`02`, year=`2020` | Impossible date | Same rules as a single field. |
| Separate day blank, month=`02`, year=`2020`, full-date structure | Incomplete | A required selected component is blank. |
| Separate month=`02`, year=`2020`, month/year structure | Valid month/year | Day is not required or invented. |
| Separate month blank, year=`2020`, month/year structure | Incomplete | Month is required in this structure. |
| Separate month and year both blank | Missing | All selected components are blank. |
| `2020-13`, confirmed `YYYY-MM` | Impossible date | Month exceeds 12; preserve month precision. |
| Separate year=`2020`, year-only structure | Valid year | Month and day are not required. |
| Separate year blank, year-only structure | Missing | No incomplete year-only state. |
| `29/02/00`, confirmed `DD/MM/YY` | Not fully assessable | No century policy; original format remains matched. |
| `30/02/2020`, no confirmed format | Not assessed | Confirmation is required before a calendar verdict. |
| `2020-02-30T12:00:00`, confirmed supported timestamp format | Impossible date | Date component fails; time validity is outside scope. |
| `2020-02-29/2020-02-30`, confirmed supported interval format | Impossible date | End calendar date is invalid. |
| `2020-03-02/2020-03-01`, confirmed supported interval format | Calendar-date components valid | Interval ordering is not assessed. |

## 8. Persistence, coverage and approval boundary

Future implementation must save the original values, confirmed format and field
roles, precision, both result dimensions, explanations, source-row identity,
exact source/configuration context and calendar-rule version. Summary categories
must be mutually exclusive within each result dimension and the main displayed
classification, per source row and mapping. Format-matched counts
include impossible dates; calendar-valid counts do not. Timestamp/interval date
component counts must not imply validation of their deferred dimensions.

Historical lexical-only results and immutable pattern catalogues remain unchanged.
They continue to state that calendar validity was not assessed. A new run is
required to obtain calendar assessments under CAL-1.0. Classification alone does
not establish a universal requirement that every dataset must contain a complete
date, reject a dataset, or introduce a new severity policy.

Step 1 ends with this document. Adding executable calendar rules, modifying
result contracts, integrating Shiny, migrating persistence or running calendar
validation belongs to later steps and requires the user's next approval.
