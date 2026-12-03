# Separate date suggestions: Step 2 sampled component values

**Authorisation:** Step 1 approved; inspect code and implement Step 2 only. No
staging/commit/push; stop before group construction/ranking and Shiny integration.
Approved conversation is the spec.

**Inspection:** date_value_sample selects up to 50 nonblank values independently
per column. Split patterns already specify one/two-digit day/month and four-digit
year widths. Component headers are now separate metadata. Reuse the deterministic
distributed sampling policy but keep original rows aligned across supplied fields.

**Design:** Factor the existing distributed index selection into a shared helper
without changing single-field sampling. New date_component_sample(columns) selects
up to 50 rows where any supplied field is nonblank. During preparation it operates
on the table's fields, independently of labels; later candidate groups can reuse
it on their supplied subsets. Keep source row numbers, eligible/population counts
and sample-only scope. Blank components remain in the aligned sample.

assess_date_component_values(values,sample) reports original sampled values and
examples, blank/nonblank counts, per-role lexical shape/plausible/out-of-range/
unsupported counts and unresolved role alternatives. Width matching uses the
existing split-pattern component widths; range clues use day 1–31, month 1–12,
year 1–9999 without a recent-year heuristic. Count ambiguous observations once in
union summaries. Mixed or unsupported values remain visible. Literal NA, signs,
decimals, outer whitespace and textual months are not silently converted.

Attach table component_sample and per-field component_values to prepared hints.
Header clues remain independent; invalid values do not erase them. No group,
semantic role, date format, calendar verdict, approval or saved mapping is assigned.
No assembling dates or inventing missing components. Full validation still covers
every selected row. Original strings, headers and positions remain exact.

- [x] Tests first: aligned/distributed bounded rows, missing components, role
  shapes/ranges, ambiguity, mixed/unsupported values, source preservation, no
  writes and full validation detecting an unsampled impossible date.
- [x] Implement shared indices, aligned sampling/assessment and preparation metadata.
- [x] Focused tests, one read-only review, installed package smoke and full suite.
- [x] Record results and stop for approval before Step 3; no staging/commit/push.

## Ledger

Baseline: previous full suite passed 3,196 assertions. Preserve approved Step 1 and
all earlier uncommitted changes. A table sample includes rows with any nonblank
field, so each field can have blanks or few observations; report those counts and
never interpret sampling as full coverage or confirmed column semantics.

New tests reproduced missing helpers/metadata before implementation. New suite
passes 75 assertions; related suite passes 563, zero failures/errors/warnings/skips.
Read-only review found no blocking issue. Isolated package install/smoke pass.
Full suite running with log outside checkout: tmp/component-values-full.log.
Do not edit R/rule files until it finishes. Remaining: full result, documentation/
Git checks and stop before Step 3. No staging, commit or push.

Task complete: full tools/test-step1.R passes 3,271 assertions, zero failures,
errors, warnings or skips (exit 0). Final git diff --check passes; index empty and
HEAD unchanged at 37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or
push. Verification: docs/verification/2026-12-03-component-values-step2.md. Stop
for user approval before Step 3; no groups, assignments or UI changes here.
