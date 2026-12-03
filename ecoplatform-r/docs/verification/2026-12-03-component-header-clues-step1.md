# Component header clues: Step 1 verification

Date: 3 December 2026. Scope: broad component-header recognition only. No commit
or push; stop before sampled-value assessment and group construction/UI changes.

## Inspection and implementation

Inspected complete-date header clues, legacy exact split grouping, sampled
format recognition, preparation metadata and split-date tests. Added a separate
date_component_header_clues helper and attached versioned component_header clues
to each positional prepared field. Whole tokens/abbreviations and comparison-only
normalization recognise compound component labels and retain context. Ambiguous
labels preserve multiple roles. Explicit non-calendar units/phrases are excluded.

Original headers/positions/values remain unchanged. No date roles/formats/groups
or confirmations are assigned. Existing date-header/ranking/format inference,
legacy group builder, Shiny controls, saved mappings and scientific rules are
unchanged. No new dependencies.

## Test evidence

Tests ran before implementation and reproduced the missing helper/metadata.
Red log outside checkout: tmp/component-header-clues-red.log.

Initial new suite passed 138 assertions. Initial related suite passed 478
assertions, zero failures/errors/warnings/skips, covering component/date clues,
sampling, ranking, guided dates and partial split dates. Log outside checkout:
tmp/component-header-clues-focused.log.

Read-only review identified article-bearing phrase variants: day_of_the_month
and month_of_the_year were ambiguous, while day_of_the_week/day_of_the_year
escaped exclusion. New regressions reproduced 10 failures before the fix. Final
new suite: **148 assertions passed**, zero failures, errors, warnings or skips.
Logs outside checkout: tmp/component-header-clues-review-red.log and
tmp/component-header-clues-review-green.log.

Cases cover broad compound names, case/separators/camel/acronym boundaries,
English/Italian/French/Spanish labels and accents, shared context, phrase semantics,
ambiguity, misleading substrings, duration/count/age exclusions, blank/duplicate
headers, exact positions/source values, no approval, no saved revision/operation
and source integrity.

Isolated package installation passed, including loading from temporary/final
locations. Installed smoke verified broad component/phrase recognition, exclusions,
ambiguity, leading-zero values, exact whitespace-bearing/blank headers and
positions, no configuration/operation changes and source integrity. Logs outside
checkout: tmp/component-header-clues-install.log and
tmp/component-header-clues-installed-smoke.log (exit 0).

Final complete tools/test-step1.R suite: **3,196 assertions passed**, zero failures,
errors, warnings or skips; exit 0. Includes all 3,048 previous assertions and
148 final component-header assertions. Final-code regressions cover date clues,
formats/ranking, confirmations/persistence, split dates, calendar, geography,
large datasets, Shiny and worker/recovery workflows. Log outside checkout:
tmp/component-header-clues-full.log.

Final git diff --check passed. Index is empty and HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push was performed.
Step 1 is complete and stops for approval before Step 2 sampled-value assessment.
