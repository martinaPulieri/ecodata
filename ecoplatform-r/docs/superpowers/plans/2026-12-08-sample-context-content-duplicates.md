# Sample Context and Automatic Content Comparison Plan

**Status:** Approved by the user and implemented in the existing code. Regression and browser verification are complete. No commit or publication
is authorized for this step.

**Goal:** Identify repeated sample contexts and compare every remaining source
column automatically, excluding only explicitly confirmed administrative IDs.
Different replicas always remain distinct.

**Architecture:** Add an automatic content mode to wide abundance under the
existing Duplicate check. Partition each source schema into confirmed sample
context, confirmed administrative IDs, and all remaining content. Group by
context using the existing spatial policy, then compare remaining content as
literal decoded text. Preserve exact-row, copied-content and custom scientific
comparisons and their historical interpretations.

**Tech stack:** Existing R/Shiny/callr/SQLite and versioned JSON catalogues; no
new dependencies and no data reshaping or source edits.

**Spec:** The proposed behavior below and the user's confirmed requirement to
keep different replicas distinct. Execute inline only after approval.

## Code inspection findings

- R/service_duplicate_execution.R already uses find_copied_content to compare
  all source columns except confirmed IDs. Its final classification requires
  differing IDs, so it cannot alone implement repeated-context/conflict analysis.
- R/validation_wide_abundance_duplicates.R still requires selected values columns
  and taxon-header checks. Automatic mode must not pretend every remaining field
  is a taxon; those fields may include notes or unused metadata.
- R/validation_scientific_duplicates.R provides exact grouping and non-transitive
  spatial fallback, but currently treats blanks in every selected value as
  insufficient. That policy must remain intact for custom scientific comparisons.
- R/service_scientific_duplicate_configuration.R supplies schema/source/parser
  binding and disjoint administrative/scientific roles; retain these safeguards.
- R/mod_scientific_duplicates.R and R/ui_taxon_column_range.R manage manual
  columns and pending client updates. Automatic mode must bypass hidden manual
  selections and pending range updates, while still invalidating confirmation
  when the comparison mode or sample/ID mapping changes.

## Proposed user flow

For new wide-abundance configurations, recommend **Sample context + all remaining
content**. The user confirms station/locality, date, optional time, replica, unit
and any other sample distinctions supplied (depth, method, effort, sample ID,
etc.). Geography alone identifies co-location, not a duplicated sample.

Confirm administrative IDs separately. A replica, scientific sample identifier
or any context field cannot also be excluded as an administrative ID. If replica
information is absent, require an explicit declaration and disclose that separate
replicas cannot be distinguished. Blank selected replicas never act as wildcards.

The app derives and previews three lists, each bound to original column positions:

1. Sample context fields, including selected spatial fields.
2. Confirmed administrative IDs excluded from comparison.
3. Every remaining content column, including abundances, notes and unassigned
   metadata. There is no inferred taxon classification and no silent omission.

All non-ID source columns are accounted for: context fields are checked in the
context stage; remaining fields are checked in the content stage. Context fields
are not checked again as content, because doing so would turn a missing-coordinate
fallback into a content conflict merely because one coordinate is blank.

For the current Venezia file, the proposed mapping gives 7 source context columns
(COD STAZ, LAGUNA, X, Y, DATA PRELIEVO, UNITA' DI MISURA, REPLICA), 1 excluded _id
column, and 228 remaining content columns (227 taxa plus STAZIONE). A constant
CRS declaration is recorded separately and does not add a source column.

Retain **Custom scientific fields** as an advanced option, including taxon ranges.
Previously confirmed manual configurations stay manual; do not silently migrate
them. Switching modes requires review and fresh confirmation.

## Comparison behavior

- Same confirmed context and identical remaining content: matching recorded
  content / duplicate candidate, even when administrative IDs differ.
- Same confirmed context and different remaining content: report the differing
  fields as possible conflicting records only after explicit confirmation that
  the context identifies one sample. Otherwise disclose unassessed differences.
- Different replica, date, unit or other distinguishing context: separate records;
  do not generate a copied-profile warning across those distinctions.
- Complete coordinates must agree alongside location, including known references.
  Missing coordinates permit explicitly less-precise locality-only candidates;
  missing selected references retain pair constraints with uncertainty. Never
  bridge conflicting known coordinate tuples through a missing-coordinate row.
- Missing essential context makes the sample comparison insufficient. Coordinates
  retain their explicit fallback exception. Country-only location remains coarse.
- Content comparison is literal. Preserve blank versus zero, case, whitespace,
  date/numeric spellings and units; perform no normalization or conversion.
- Blank content does not automatically make the whole row unassessable. Identical
  recorded content may include blanks, but results disclose incomplete content;
  this does not establish that the missing underlying measurements were equal.
  A blank/value difference is displayed as an incomplete-content difference,
  rather than silently filled or described as a known numeric disagreement.
- If no remaining content columns exist, require mapping review or use the
  existing exact-row check. If a row has no nonmissing remaining content at all,
  report insufficient content rather than a positive sample-content match.

Exact repeated rows still compare every source column, including IDs. Existing
copied-content findings retain their meaning. Results can overlap; unique
affected-row counts must be unions, not sums of the three checks' counts.

## Implementation tasks after approval

### 1. Confirmed mode and authoritative column partition

**Files:** R/service_scientific_duplicate_configuration.R;
R/validation_wide_abundance_duplicates.R; new
R/validation_sample_content_duplicates.R;
tests/testthat/test-sample-content-configuration.R.

- [x] Write failing tests for the automatic context/ID/content partition, no
  overlap, replica protection, empty remaining columns, and explicit mode changes.
- [x] Add content_mode=all_remaining, with missing mode meaning the existing
  selected-fields behavior for historical declarations. New UI configurations
  propose automatic mode, but saved manual comparisons are never reinterpreted.
- [x] Implement validate_sample_content_comparison(comparison, schema), returning
  validated context/ID positions and server-derived remaining positions. Freeze
  the derived list, headers, source hash and parser/schema context in confirmation.
- [x] Test stale schema/parser/source rejection and independent custom defaults.

### 2. Context-first automatic comparison

**Files:** new R/validation_sample_content_duplicates.R;
tests/testthat/test-sample-content-duplicates.R.

- [x] Write failing tests for same-context copies, different IDs, separate
  replicas/dates/units, known-value differences and unconfirmed sample identity.
- [x] Add tests for projected/geographic coordinates, locality fallback without
  incompatible-coordinate bridging, blank context, blank STAZIONE, zero versus
  missing, incomplete-content differences, all-missing content and cancellation.
- [x] Implement find_sample_content_duplicates(data, comparison, cancelled),
  using validated partitions, existing exact-string/spatial grouping primitives
  and direct row comparisons. Do not construct a sample-by-taxon long table.
- [x] Return existing match/conflict/insufficient grouping conventions plus
  missing-content evidence and differing original column positions. Keep the
  custom scientific missing-value policy unchanged.

### 3. Worker dispatch, versioned evidence and coverage

**Files:** R/service_scientific_duplicate_execution.R;
R/validation_scientific_duplicates.R; new
inst/rules/scientific-duplicates-1.5.json;
R/ui_scientific_duplicates.R; affected result rendering;
tests/testthat/test-sample-content-execution.R.

- [x] Write failing tests for frozen mode/partition/rules, full-column coverage,
  source integrity, historical results, overlapping counts and output budgets.
- [x] Dispatch automatic mode separately from custom wide comparisons; preserve
  catalogue versions 1.0-1.4 and existing long-format behavior.
- [x] Report context and remaining-content counts, excluded IDs, original rows,
  replica/unit information, spatial precision, differences and missingness.
  Do not call all remaining fields taxa. Preserve full evidence when compact
  displays prioritize differing fields.
- [x] Verify whole-group limits, partial coverage and cancellation in real workers.

### 4. Simplified UI and reviewable preview

**Files:** R/mod_scientific_duplicates.R; R/ui_taxon_column_range.R;
tests/testthat/test-sample-content-shiny.R; user/API documentation.

- [x] Write failing tests for mode defaults, all three preview lists, confirmation
  invalidation and no writes from draft changes.
- [x] Hide manual taxon/range selection in automatic mode. Show server-derived
  context/ID/content counts and expandable lists. Unassigned columns remain visible.
- [x] Ensure hidden custom selections and pending range updates neither affect
  automatic content nor block its Run. Mode changes invalidate confirmation;
  only the selected mode is saved. Preserve compatible custom drafts for review.
- [x] Keep Next navigation-only and preparation dependent on selected checks.

### 5. Acceptance, regression and user review

- [x] Verify the current 468-row Venezia file using confirmed context and _id,
  with all 228 remaining fields compared automatically. Report actual results
  rather than assuming the earlier manual-column outcome must be identical.
- [x] Use separate synthetic fixtures for changed IDs, different replicas,
  changed abundances, changed notes, blank unused columns, incomplete content,
  aggregate/unit distinctions and missing-coordinate fallback.
- [x] Run affected tests, full source suite, installed package/worker checks,
  browser verification and independent review. Verify source bytes are unchanged.
- [x] Show results and stop for feedback. Do not commit, push, merge or proceed
  to another feature without a separate user request.

## Planning self-review

The main pitfalls identified during inspection are explicitly covered: context
columns checked twice would defeat spatial fallback; treating every remaining
blank as essential would block the blank STAZIONE column; switching modes must
not reuse hidden range state or old confirmation; and all-remaining matching must
not falsely claim every column is a taxon. Existing uncommitted features and
historical comparisons remain preserved throughout implementation.
