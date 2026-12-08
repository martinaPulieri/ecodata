# Wide-format Abundance Duplicate Check Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline execution after user approval. Track steps with the checkboxes below. This document is a proposal, not authorization to implement, commit, push or merge.

**Goal:** Compare wide abundance samples under Duplicate check while always keeping different replicas distinct.

**Architecture:** Add an explicitly confirmed wide layout to the existing abundance profile. Compare rows directly using sample identity and the vector of selected taxon values; do not pivot or edit the source. Reuse source/schema guards, spatial fallback, saved findings, worker cancellation and result budgets.

**Tech Stack:** Existing R, Shiny, callr, SQLite and versioned JSON rule catalogues; no new dependencies.

**Spec:** The proposed design in this document, together with the user's confirmed requirement: "Different replicas should remain distinct, even if their abundance profiles are identical."

## Proposed design

### Scope and approaches

Recommend a direct whole-sample comparison for the first version. A virtual long-table comparison could additionally detect repeated individual-taxon observations, but would expand row counts and require another reporting model. Neither approach requires changing the supplied file. Per-taxon partial-duplication checks and automatic taxonomic reconciliation are outside this first version.

The existing exact repeated-row and confirmed administrative-ID checks remain available. Wide abundance is an additional scientific comparison within the same Duplicate check checkbox, not another check to select.

### Confirmed mapping

Under Abundance, add a layout choice: Long (taxa in rows) or Wide (taxa in columns).
Long remains the default for existing saved comparisons. Wide requests:

- Taxon abundance columns, whose original headers identify the taxa. Do not request one scientific-name column.
- Date, optional time, and station/locality/country fields.
- Optional coordinate type: geographic latitude/longitude or projected X/Y; select both components together and optionally a reference-system/datum field. Record a confirmed constant CRS label when the source has no such column, or disclose that it is unspecified.
- Replica fields, or an explicit declaration that the table has no replica information. Suggested replica headers require user confirmation. A selected replica is scientific identity and cannot be excluded as an administrative ID.
- Unit/quantity-type fields, or a confirmed constant unit when no column supplies it. Unknown units must be disclosed; mixed or unspecified units cannot be assumed equivalent.
- Other sample distinctions when supplied: depth, method, size fraction, sampled area/effort, sample identifier, etc. Administrative row IDs remain a separate optional role.

For the supplied Venezia example, propose COD STAZ and LAGUNA for location, DATA PRELIEVO for date, GAUSS BOAGA OVEST X/Y for projected coordinates, REPLICA for replica, UNITA' DI MISURA for units, and the 227 taxon columns for abundances. These are reviewable suggestions, not automatically approved mappings. STAZIONE is not required merely because it exists; its first rows are blank.

### Comparison rules

Sample identity consists of the confirmed location/date/time, replica, unit/type, and other selected sampling distinctions. Apply spatial comparison within that identity:

1. If both records have complete selected coordinates, require the coordinate pairs and known selected reference systems to agree alongside location.
2. If a coordinate pair is missing, use location alone and flag the candidate as less precise. Missing coordinates must never bridge conflicting known coordinate tuples. An unspecified reference system retains coordinate comparison with an uncertainty flag.
3. Different replicas are always distinct, even with identical taxon values. Do not produce a cross-replica copied-profile warning. Never compare raw replica counts with aggregate density as the same sample: replica and unit/type distinguish them.
4. Same confirmed sample identity and all selected taxon abundances identical: matching wide-abundance sample candidate. Confirmed administrative row IDs may differ.
5. Same confirmed sample identity but differing abundances: possible conflicting sample records, with the differing taxon columns shown. Only assess conflicts when the user confirms that the selected fields identify one sample; otherwise disclose that conflicts could not be assessed.
6. Missing essential identity or any selected abundance value: insufficient information for the whole-sample comparison. Zero remains a valid value. Do not fill missing abundance with zero or treat blank/declared-missing values as evidence of a match.

Compare decoded text literally, consistent with current checks. No implicit trimming, numeric conversion, date parsing, unit conversion, coordinate rounding or taxonomy resolution. Consequently 1 and 1.0 remain different spellings. Equal totals or equal presence/absence are insufficient when any taxon abundance differs. Equal profiles across different stations, dates, replicas or units do not establish duplicate samples.

Repeated or blank selected taxon headers require a mapping warning and explicit disambiguation before a scientific sample comparison; never combine or rename them automatically. Exact-row comparison remains independently available.

### Results

Show matching sample groups, possible conflicts, and insufficient rows. Include original data-row numbers, administrative IDs when selected, station/date, replica, unit, spatial precision and taxon columns/values explaining conflicts. Display the selected taxon-column count so users can see the breadth of the comparison. Disclose absent sampling metadata and reference-system uncertainty.

Keep overlapping exact/scientific findings understandable: unique affected-row counts are unions, not sums. Retain original headers and column positions for traceability. Large findings follow existing whole-group/member budgets and cancellation behavior; never silently truncate assessed taxon columns.

## Global constraints

- Different replicas remain distinct, even when their abundance profiles are identical.
- Within-table comparisons only; no source edits, record deletion, automatic aggregation or long-format export.
- Next remains navigation only. Wide field preparation occurs only when Duplicate check is selected.
- Preserve existing long-format comparisons, earlier rule snapshots and saved results.
- Configuration, source hash, table schema, selected header positions and parser confirmation remain bound to the reviewed context.
- No implementation, commit, push or merge until the user approves further work. Approval of implementation does not itself request a later GitHub publication.

## Review focus

- Replica and aggregate identity must constrain every scientific comparison, including coordinate fallback.
- Projected X/Y values must not be interpreted as latitude/longitude or converted during duplicate detection.
- Many shared zeros, equal totals or incomplete vectors must not create spurious duplicate samples.
- Large sets of taxon columns must remain fully compared with bounded findings and responsive cancellation.
- Changing a layout, selected taxon columns, source schema or parser must retire stale confirmation without changing historical results.

## File responsibilities and interfaces

- Modify R/mod_scientific_duplicates.R: layout and wide field controls; confirmed declarations and preservation of compatible drafts.
- Modify R/service_scientific_duplicate_configuration.R: validate/save wide declarations; preserve existing long declarations and retirement rules.
- Create R/validation_wide_abundance_duplicates.R: validate wide roles and compare sample identities and abundance vectors.
- Modify R/service_scientific_duplicate_execution.R: dispatch wide comparisons, bind explanatory findings and enforce existing lifecycle/budgets.
- Modify R/ui_scientific_duplicates.R and, if required, R/mod_validation_results.R: sample-oriented summaries and taxon differences.
- Add inst/rules/scientific-duplicates-1.4.json and extend catalogue dispatch in R/validation_scientific_duplicates.R without editing old catalogues.
- Add tests/testthat/test-wide-abundance-duplicates.R, test-wide-abundance-configuration.R and test-wide-abundance-shiny.R.
- Update docs/user-guide/scientific-duplicates.md and the affected API documentation; record final verification separately.

Proposed interfaces: existing profile abundance gains layout=wide (missing layout means long). Wide declarations retain selected column positions and add replica positions, coordinate_type, optional constant unit/CRS and an explicit replica-presence declaration. The new internal find_wide_abundance_duplicates(data, comparison, cancelled=function()FALSE) consumes decoded character columns plus the validated wide declaration and returns matching/conflicting/insufficient row groups, spatial precision and taxon-difference positions using the existing summary conventions. The worker performs the same authoritative source/schema/reading checks before dispatching either layout. New wide comparison records are versioned; historical records keep their prior interpretation.

### Task 1: Confirmed wide mappings and backward compatibility

- [x] Write failing configuration tests for layout=wide, multiple taxon columns, replica identity, projected pairs and unit declarations. Assert that an old abundance declaration without layout is still interpreted as long.
- [x] Run those tests and verify the new behavior is absent before changing code.
- [x] Add wide declaration validation and persisted layout/schema/reading context. Reject overlapping administrative/scientific roles, incomplete coordinate selections and ambiguous selected taxon labels.
- [x] Verify parser/schema/layout changes invalidate confirmation, while unrelated selected checks preserve compatible drafts.

### Task 2: Whole-sample duplicate and conflict detection

- [x] Write failing core tests: same key/vector matches; changed row ID still matches; different replicas, dates, locations or units stay distinct; a changed taxon value produces a conflict only with confirmed sample identity.
- [x] Add tests for zeros versus missing values, equal totals with different taxon vectors, differing numeric spellings, and more than two group members with overlapping matching/conflict findings.
- [x] Add geographic and projected coordinate tests, including precise matches, locality fallback, unknown CRS and missing-coordinate records that cannot connect incompatible known locations.
- [x] Implement direct row/vector comparison, reusing existing exact-value and spatial grouping primitives where their contracts fit. Do not construct a full sample-by-taxon long table.
- [x] Run the new core tests and existing coordinate/time/long-abundance tests; require no regressions.

### Task 3: Worker execution and saved findings

- [x] Write failing execution tests for rule freezing, authoritative source/schema guards, cancellation, unchanged source files, unique affected-row counts and whole-group output limits across wide findings.
- [x] Add scientific catalogue 1.4, wide dispatch and versioned result binding. Preserve 1.0-1.3 execution and historical results.
- [x] Verify every selected taxon column participates even when results display a bounded explanation; disclose any evaluation limits.
- [x] Run execution and persistence tests against a temporary repository.

### Task 4: Shiny setup and explanatory results

- [x] Write failing UI tests for Wide layout controls, replica/no-replica confirmation, units, projected coordinates, selected-only preparation, draft retention and stale-confirmation retirement.
- [x] Add controls under the existing Duplicate check, plus sample-oriented result labels and differing-taxon details. Preserve long-layout controls and exact-row results.
- [x] Verify selecting other checks or clicking Next neither prepares nor saves wide settings.
- [x] Run the affected Shiny/duplicate tests and update user/API documentation.

### Task 5: Verification and user review

- [x] Run tools/test-step1.R with the configured project R libraries; require zero failures/errors/warnings in the source test suite.
- [x] Build/check the installed package and exercise an actual background worker. Report any existing package warning separately.
- [x] Verify the Venezia file with confirmed wide mappings and synthetic copies: one same-replica copy with a changed row ID, one different-replica identical profile, one same-sample changed abundance, one aggregate/unit distinction, and one missing-coordinate fallback. Original data remain untouched; synthetic cases live in temporary fixtures.
- [x] Inspect browser results, row numbers/IDs, replica/unit labels and taxon differences; obtain independent review of the final change.
- [x] Show results and limitations to the user and stop before further features or GitHub publication.

## Planning self-review

All five review-focus conditions have explicit configuration/core/worker/UI tests above. This plan deliberately starts with whole-sample comparisons and defers partial per-taxon duplication and automatic taxonomic normalization. Proposed mappings and new interface details remain subject to user approval.

**Status:** User approved implementation on 2026-12-08. Implemented and verified:
4,236 full-suite assertions and 51 final wide assertions passed; installed worker
and browser checks passed. See docs/verification/2026-12-08-wide-abundance-duplicates.md.
No commit, push or merge was performed; waiting for user review before further work.
