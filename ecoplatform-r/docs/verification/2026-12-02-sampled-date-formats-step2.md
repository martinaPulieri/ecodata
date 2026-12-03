# Sampled date-format recognition: Step 2 verification

Date: 2 December 2026. Authorised scope: recognise date formats independently of
column labels using sampled values. No commit/push; stop before Step 3.

## Inspection and implementation

Previously date_column_clues used a loose expression on the first eight
nonblank observations, while infer_date_format matched all distinct values.
The two paths now share deterministic distributed sampling and the existing
date_pattern_match recogniser with the unchanged date-patterns-1.3 catalogue.

Matching examines at most 50 nonblank observations, retaining original strings,
data-row numbers and counts. Pattern hits retain observation weights; recognised
counts use the union of matches. Three distinct original examples are available
as backend metadata for subsequent UI work. A suggested format must match the
whole sample. Header clues never restrict format recognition. Mixed observations
retain observed formats and unmatched counts; ambiguity remains unresolved when
the existing month-position order clue cannot choose between lexical candidates.
Impossible dates remain eligible for format recognition and later calendar checks.

No UI controls, saved declarations/schema, source values, calendar/geographic
rules or runtime launch settings changed. The table reader still parses the
whole input; matching alone is sample-bounded. Suggestions are unconfirmed and
never replace validation of all selected rows.

## Test evidence

The new tests failed before implementation because bounded/distributed sampling,
recognition metadata and label-independent exact matching were absent. Red log:
tmp/sampled-date-formats-red.log outside the checkout.

Focused suite: **300 assertions passed**, zero failures, errors, warnings or
skips. This includes 180 new assertions, 37 approved Step 1 assertions and the
existing date-workflow, two-digit-year and timestamp-progress tests. Log:
tmp/sampled-date-formats-focused.log outside the checkout.

Cases cover all 12 supported nonsplit patterns with arbitrary, blank and
misleading labels; deterministic 50-observation sampling across 1,000 values;
original blanks/literal NA/outer whitespace; repeated observation weights;
ambiguous slash dates; mixed, unsupported and malformed samples; late conflicting
formats; impossible calendar dates; and no automatic declaration or source edit.
A real validation with an unsampled error at row 2 proves all 100 rows are still
validated and the original error is reported.

Fresh read-only review found no actionable issue. Isolated package installation
and installed-package smoke tests passed. Smoke cases include arbitrary labels,
distributed sampling/counts, ambiguous order, late conflicts, impossible dates
and preservation of original text. Logs: tmp/sampled-date-formats-install.log and
tmp/sampled-date-formats-installed-smoke.log outside the checkout. The final
installation used the Windows locale and completed without startup warnings.

Full regression suite (`tools/test-step1.R`): **2,845 assertions passed**, zero
failures, errors, warnings or skips; exit 0. This includes all 2,665 previous
assertions and 180 new assertions. Log: tmp/sampled-date-formats-full.log outside
the checkout. Calendar, geographic, partial-date, Shiny, persistence and worker
regressions passed.

Final `git diff --check` passed. HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push was performed.
Step 2 is complete and stops for approval before Step 3.
