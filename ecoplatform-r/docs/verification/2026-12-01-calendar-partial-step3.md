# Calendar validity Step 3 verification

## Authorised scope and inspection

The user approved Step 2 and authorised calendar checks for month/year and
year-only dates, with no commit/push and a stop before further steps. Inspection
found that the existing core already recognised YYYY-MM, YYYY, named month/year
and named year formats, but returned `partial_precision_deferred` after matching.
It also already gated missing/incomplete values, confirmation, bindings and exact
lexical matching. This increment extends that core without adding formats,
Shiny integration, persisted-result contracts or source-value conversion.

## Implementation

- Share component range issues between full and partial dates. Full dates retain
  their independent month-length/leap-year checks and original issue ordering.
- After a confirmed match, partial values receive year range 0001–9999 and, only
  when supplied, month range 1–12 checks.
- Valid outputs use `valid_month_year` or `valid_year`, `scope = partial_date`
  and the supplied precision. Invalid values retain format matched and use
  component-specific invalid reasons. No day/month is invented and partial
  `days_in_month` remains NULL.
- Preserve original strings/zeros, required-role missingness, structure failures,
  exact format gating and unresolved two-digit-year policy.
- Core engine is `calendar-dates-core-0.2`. The result shape and CAL-1.0 identifier
  remain unchanged. Historical lexical catalogues and saved runs are untouched.

## Verification evidence

1. Tests first failed on the existing deferred verdicts before implementation
   (`tmp/calendar-partial-red.log`, outside the checkout).
2. Calendar suites: **527 assertions passed**, zero failures/errors/warnings/skips.
   This comprises 353 partial checks and 174 existing core checks. The old Step 2
   assertions requiring deferral were replaced by actual partial-precision cases;
   the original Step 2 verification remains a historical record.
3. Selected calendar/date/contract compatibility suite: **889 assertions passed**,
   zero failures/errors/warnings/skips. It includes both calendar suites and
   date-coverage, date-engine, date-review, date-workflow, partial-split-dates,
   timestamp-progress, two-digit-years, validation-configuration,
   validation-mappings and validation-results. The 527 calendar assertions are
   included in 889. Unrelated geography/linkage suites were not rerun.
4. Cases cover all months, zero/out-of-range months, year bounds/zeros, month/year
   valid independently of leap-day differences, year-only supplied components,
   reordered roles, missing/incomplete values, mismatches/unconfirmed formats,
   no silent downgrade of incomplete full dates, immutable catalogue versions,
   and preserved leading zeros. Mocked arithmetic confirms gates run first.
5. Isolated installation succeeded with temporary/final package load checks.
   Installed public API smoke checks returned valid month/year for `2020-02`,
   invalid month for `2020-13`, valid year retaining `0001`, and invalid year for
   `0000`. They checked absent inferred components and unchanged full-date leap
   behaviour for 1900/2000.
6. A fresh read-only reviewer found no actionable bug or Step 3 scope violation.
   Generated API help and user guides were updated; `git diff --check` passed.

No calendar checks have been enabled in Shiny or existing saved-result runners.
The next step awaits user approval. Nothing committed or pushed.
