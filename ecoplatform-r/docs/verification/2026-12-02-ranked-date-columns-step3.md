# Ranked date-column display: Step 3 verification

Date: 2 December 2026. Authorised scope: display/rank suggested date columns.
No commit/push; stop before Step 4.

## Inspection and implementation

Inspected the date preparation service, Shiny date module, column choice helper,
sampled recogniser, candidate clues, CSS and existing workflow/calendar tests.
The original UI listed all columns in source order and showed examples only
after selection. Step 2 already supplied all required sample metadata.

Added rank_date_columns as a pure consumer of existing hints, attaching sorted
suggestions to each prepared date_fields table. Ranking uses header+values,
non-bare-year value evidence, header-only evidence, then year-like values alone;
within tiers it sorts by support fraction, count and source position. Ambiguous
formats do not lower column rank. Ranking never assigns semantic roles or confirms
fields/formats.

Added the suggestion table and grouped picker in the Single field(s) Shiny
panel. The table shows sample limitations/counts, lexical patterns, original
examples and data-row numbers. Header/value text is escaped. Every column remains
selectable exactly once; saved selections and manual format overrides survive.
No new confirmation controls, declarations/schema, source edits, calendar or
geographic changes. Split selectors retain their existing behaviour.

## Test evidence

Tests were written and run before implementation. Missing rank/display functions
and absent ranked UI/choices caused the expected red result. Log outside the
checkout: tmp/ranked-date-columns-red.log.

New focused tests: **40 assertions passed**, zero failures, errors, warnings or
skips. Cases cover evidence tiers, sample support/ties, ambiguous order, numeric
year caution, duplicate/blank headers, original examples/row positions, unsupported
values, escaped malicious-looking text, no-suggestion guidance, all column options,
no automatic field selection/declaration/validation, saved manual fields, format
overrides and source integrity. Log: tmp/ranked-date-columns-green.log.

Related regression suite: **409 assertions passed**, zero failures, errors,
warnings or skips. Includes Step 1/2, existing date workflow, calendar Shiny,
partial split dates, timestamps and two-digit years. Log outside the checkout:
tmp/ranked-date-columns-focused.log.

Fresh read-only review found no actionable defects in ranking/display, positional
choices, escaping, selection preservation or confirmation boundaries.

## Browser verification

Launched a separate Shiny preview on http://127.0.0.1:8803 with 100 synthetic rows
in a dedicated non-synchronised local runtime. The existing app/user datasets
were not altered. Real Save/preview and background Next showed the ranked table:
DATA PRELIEVO (ambiguous), sampling_date (mixed), col_17 (values only), year_hint
(numeric year caution). Sample counts show 50 of 100 non-empty values.

The initial visual check found original examples beyond the desktop table width.
Scoped fixed-layout/wrapping CSS corrected this. Restarted the synthetic preview
to reload includeCSS and verified all five table columns, including originals,
at the normal desktop viewport. CSS-only changes do not affect the frozen R/rule
code fingerprint used by validation workers.

Verified the dropdown visibly groups suggestions in rank order, followed by Other
columns. Selecting DATA PRELIEVO displayed the original 03/04/2011 value and the
ambiguous-order explanation with no format selected. Run remained disabled until
a format was supplied. No validation was submitted in this browser check.

Final isolated package installation and smoke passed (exit 0), using real
registration, preparation, ranking and UI rendering. It retained ambiguity and
all manual choices, escaped source text, preserved source bytes/integrity, and
created no date declaration or validation run. Logs outside checkout:
tmp/ranked-date-columns-install.log and tmp/ranked-date-columns-installed-smoke.log.

The user explicitly paused work before full-suite completion. The full run was
stopped at shiny-clarifications with no reported failure so far; it does not count
as a completed passing run. Full-suite verification and final Git checks remain
pending for resumption. No staging, commit or push was performed.

## Completed after resumption: 3 December 2026

Inspected the saved checkpoint and current implementation. No implementation
changes were necessary. Restarted the complete tools/test-step1.R suite from the
beginning: **2,885 assertions passed**, zero failures, errors, warnings or skips;
exit 0. This includes all 2,845 prior assertions and 40 new Step 3 assertions.
Calendar, geography, large-dataset, partial-date, Shiny, persistence, recovery and
worker regressions passed. Fresh log outside the checkout:
tmp/ranked-date-columns-full-resumed-20261203.log.

Final git diff --check passed. The index is empty and HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push was performed.
Step 3 is complete and stops for user approval before Step 4.
