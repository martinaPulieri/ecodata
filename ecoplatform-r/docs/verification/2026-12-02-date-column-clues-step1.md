# Date-column suggestions Step 1 verification

Date: 2 December 2026. Scope: combine header and value clues only. No commit/push;
stop for approval before Step 2.

## Inspection and implementation

The original suggest_date_mappings used a broad substring expression and the
first eight nonblank values. It reported header evidence even when both header
and values supported the field. Guided Shiny controls and format inference are
separate later layers.

Added R/date_column_suggestions.R for comparison-only header normalization and
independent header/value evidence. R/validation_structure.R now uses those clues
to nominate unconfirmed mappings. Explicit and token-based names avoid incidental
metadata/geodeticDatum/identifier matches. Named malformed/blank columns remain
candidates; values can nominate otherwise uninformative fields. Year-like numeric
values retain their existing provisional candidacy with an explicit semantics
caveat. No role, format, confirmation or calendar verdict is inferred.

The existing sample size/value-shape screen is unchanged; the 50-value sample,
recogniser integration, ranking/display and separate confirmations are deferred.
No UI, persistence schema, calendar/geographic rule or runtime change was made.

## Test evidence

New tests reproduced seven failures before implementation: misleading header
matches and missing combined/caveated evidence (`tmp/date-column-clues-red-final.log`
outside the checkout). The implementation passed 34 focused assertions with zero
failures, errors, warnings or skips (`tmp/date-column-clues-green.log`, exit 0).

Cases cover ten alias variants, malformed and blank named fields, misleading
substrings, header-only/value-only/combined clues, numeric-year caution, duplicate
headers and positional IDs, original values, existing split groups, ambiguous
03/04/2011 with no inferred format, no saved configuration/operation changes and
unchanged source hashes.

Read-only review identified a compatibility regression for time header tokens.
A new regression reproduced the missing time, sampling_time and EventTime
candidates. Matching the complete time token fixes it without matching runtime.
The final focused suite passed **37 assertions**, zero failures, errors,
warnings or skips (`tmp/date-column-clues-review-green.log`, exit 0).
The pre-fix full run was stopped so only final-code results count as verification.

Read-only re-review found no remaining actionable issue. Isolated package
installation passed, including loading from temporary and final locations.
The installed-package smoke produced only the expected DATA PRELIEVO candidate,
recorded both clues, excluded metadata/geodeticDatum, and preserved unconfirmed
original values; exit 0. Evidence: `tmp/date-column-clues-install.log` and
`tmp/date-column-clues-installed-smoke.log` outside the checkout.

Final full suite (`tools/test-step1.R`): **2,665 assertions passed**, zero failures,
errors, warnings or skips (`tmp/date-column-clues-final-full.log` outside the
checkout). This includes the 37 new clue assertions and all earlier tests.

Final `git diff --check` passed. HEAD remains
`37f82e024ece2cf2efe4065294eb7b9642bd40b4`; no staging, commit or push was performed.
Step 1 is complete and awaits approval before Step 2.
