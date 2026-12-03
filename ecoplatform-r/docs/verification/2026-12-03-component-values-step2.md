# Sampled component values: Step 2 verification

Date: 3 December 2026. Scope: sampled component-value assessment only. No commit
or push; stop before group construction/ranking and Shiny integration.

## Inspection and implementation

Inspected the existing single-field sampler, component headers, immutable split
patterns, lexical matcher and preparation service. Independent nonblank samples
could misalign component rows. Added date_component_sample for aligned source-row
sampling and assess_date_component_values for independent shape/range evidence.
The existing distributed index selection is shared without changing single-field
sampling output. Preparation attaches table-level component_sample and per-field
component_values metadata, independently of header labels.

Widths use existing split-numeric definitions; ranges are suggestion clues only.
Original text/rows/blanks remain intact. Union summaries do not double count
overlapping day/month matches. No date assembly, semantic role/group/format
assignment, source edits, confirmations, persistence or scientific-rule changes.
Single-field suggestions and Shiny controls are unchanged. No new dependencies.

## Test evidence

New tests ran before implementation and reproduced missing helpers/metadata.
Red log outside checkout: tmp/component-values-red.log.

New tests: **75 assertions passed**, zero failures, errors, warnings or skips.
Covers aligned missing parts, distributed deterministic cap across 1,000 rows,
coverage metadata, late range conflicts, numeric widths/ranges, ambiguous day/month,
leading-zero/ancient years, unsupported text/NA/whitespace/signs/decimals/two-digit
years, empty/misaligned samples, duplicate positions, label independence, original
examples, no writes and source integrity. A real 100-row validation reports an
unsampled row-2 day=99 as impossible_date despite plausible sampled day evidence.
Log outside checkout: tmp/component-values-green.log.

Related regression suite: **563 assertions passed**, zero failures, errors,
warnings or skips. Covers header clues, prior single-column sampling/ranking,
date workflow and partial split dates. Log: tmp/component-values-focused.log.

Fresh read-only review found no blocking correctness or scope issues, confirming
row alignment, shape/range separation, union counting, preserved originals and
independent header evidence. No review fix was required.

Isolated package installation passed, including loading from temporary/final
locations. Installed smoke exercised aligned blanks/rows, unresolved day/month
alternatives, preparation integration, no calendar verdict or saved changes and
source integrity. Logs outside checkout: tmp/component-values-install.log and
tmp/component-values-installed-smoke.log (exit 0).

Final complete tools/test-step1.R suite: **3,271 assertions passed**, zero failures,
errors, warnings or skips; exit 0. Includes all 3,196 previous assertions and
75 new Step 2 assertions. Final-code regressions cover headers, sampling,
single/split dates, calendar, geography, large datasets, saving/restoration,
Shiny and worker/recovery workflows. Log outside checkout:
tmp/component-values-full.log.

Final git diff --check passed. Index is empty and HEAD remains
37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push was performed.
Step 2 is complete and stops for user approval before Step 3 group construction.
