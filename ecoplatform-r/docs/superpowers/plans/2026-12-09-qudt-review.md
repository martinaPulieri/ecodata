# QUDT Measurement Review Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the approved offline QUDT comparison and review decisions without modifying source data.

**Architecture:** A pinned catalogue feeds a pure expression matcher and a scoped summary service. An inline Shiny vocabulary section edits decisions bound to the exact source/scope hash; configuration persistence recomputes results and validates decisions.

**Tech Stack:** R 4.4, Shiny, jsonlite, digest; Python rdflib only for catalogue preparation, not runtime.

**Spec:** docs/decisions/qudt-review-design.md

## Global Constraints

- Original dataset remains unchanged. No conversion, harmonisation or dimensional compatibility checks.
- Unknown, custom and unmatched units can be reviewed and saved.
- Case-sensitive symbols; suggestions never replace literal source evidence.
- Continue in existing feat/unit-source-mapping checkout containing approved step 1 work. Do not commit unrelated work or publish.

## Review Focus

- Short symbols with different case must never receive a silent correction.
- Ambiguous labels/symbols must retain all candidates.
- Source edits, navigation and reversion must not revive obsolete decisions.
- Full-scope counts must include units beyond the five-row preview and retain source conflicts.
- Saving/reopening must preserve original bytes, qualifiers, provenance and draft review progress.

### Task 1: Catalogue and matching

**Files:** Create tools/build-qudt-catalogue.py, inst/qudt/*, R/unit_vocabulary.R, tests/testthat/test-unit-vocabulary.R.

**Interfaces:** `qudt_catalogue()` returns version/provenance, units and lookup index; `match_qudt_unit(expression,catalogue=qudt_catalogue())` returns original expression, status, match method and candidate URIs; `search_qudt_units(query,catalogue=qudt_catalogue())` returns bounded candidate units.

- [ ] Write and run failing tests for exact °C/mm, multilingual labels, ambiguous symbols, case-only suggestions, missing/unmatched, deprecated entries and offline catalogue integrity.
- [ ] Build a complete versioned catalogue from official QUDT Turtle with a real RDF parser; retain language tags and attribution/checksums.
- [ ] Implement matching with exact identifiers/symbols before labels, and conservative nonbinding suggestions.
- [ ] Run testthat filter unit-vocabulary; expect zero failures/warnings.

### Task 2: Scoped checks and persistence

**Files:** Create R/unit_vocabulary_review.R; modify R/unit_source_mappings.R, R/service_unit_information.R; extend tests/testthat/test-unit-vocabulary.R.

**Interfaces:** `check_unit_vocabulary(table,mapping,metadata_sources=list(),decisions=list())` returns distinct expression results, row coverage and catalogue provenance. Decisions bind an exact expression to selected URI/custom description/unresolved. Persist per mapping as vocabulary_review with source signature.

- [ ] Add failing tests for full-scope counts, long-table scope, source ambiguity, explicit dimensionless, selected interpretations, custom descriptions, stale decisions and immutable save/reopen.
- [ ] Reproduce invalid nonempty header draft save and confirmed-header rejection with affected header.
- [ ] Implement summary, decision validation and save-time recomputation. Mark reviews stale on reading changes. Permit invalid header drafts but prohibit their confirmation.
- [ ] Run unit-information and unit-vocabulary tests; expect zero failures/warnings.

### Task 3: Measurement review UI

**Files:** Create R/unit_vocabulary_panel.R; modify R/mod_unit_information.R, inst/www/workspace.css, docs/user-guide/unit-information.md; create tests/testthat/test-unit-vocabulary-shiny.R.

**Interfaces:** Existing module retains source-only review hashes; vocabulary decisions have independent source-signature binding and invalidate measurement confirmation on editing. Inline summary, expression selection, QUDT search, interpretation/custom/unresolved actions, linked definitions.

- [ ] Write failing Shiny tests for automatic checks, multiple expressions, selection/custom saving, progress 100%, navigation/reopening and source edits invalidating decisions.
- [ ] Add panel after source evidence; preserve existing arrows/progress and source preview; ensure all user text is HTML escaped.
- [ ] Run focused tests, entire project suite, installed-package loading and visual browser review. Document results and update ledger.

## Execution record

User explicitly approved the design and requested implementation; proceed inline without another approval gate. Use the existing feature checkout to preserve uncommitted step 1 changes. No commit/push requested. Track task outcomes below; review the final diff with a fresh reviewer before completion.

- Baseline: all 121 existing unit-information assertions passed.
- Task 1: complete. Generated 2,945 units / 21,212 terms from official QUDT 3.5.4 using rdflib 7.6.0; matcher tests observed RED then GREEN.
- Task 2: complete. Forty QUDT assertions pass, including full-scope counts, custom save and header draft regression (RED then GREEN). Source integrity is checked on save; source edits cannot retain interpretations.
- Pre-flight: Task 1 catalogue shape feeds Task 2 summary and Task 3 panel. Task 2 source signature excludes service-added integrity bindings; those bindings continue to be validated independently by the source resolver/service.
- Task 3 implementation complete. Focused source/QUDT suite: 195 assertions, zero failures/errors/warnings/skips (tmp/qudt-focused-final.log).
- Final review fixed: shared saved field declarations lost decisions or failed partial saves. Added partial/all-field reopen regression RED→GREEN; unchanged source decisions are explicitly projected onto surviving fields.
- Final review fixed: source conflicts after preview row 5 were invisible. Added row-6 conflict regression RED→GREEN and independent full-scope source discrepancy summary. Vocabulary recognition does not resolve source conflicts.
- Related persistence boundary fixed: service-added linked-metadata integrity bindings prevented restoring decisions. Dedicated metadata test RED→GREEN; vocabulary source signatures exclude bindings while existing service validates them independently.
- Verification complete: frozen snapshot tmp/qudt-final-snapshot, all 99 project test files in four isolated workers: 4,518 assertions passed, zero failures/errors/warnings/skips. Evidence: tmp/qudt-final-regression-2026-12-09/summary.txt and worker logs; master tmp/qudt-final-parallel.log. Browser/desktop automation timed out; HTTP preview returned 200. Visual verification remains unavailable and is not claimed.
- Installed-package smoke passed: bundled QUDT integrity and mm recognition; explicit custom decision persists separately; registered source integrity, original bytes and `<0.5 mg/L` qualifier unchanged; rendered panel includes the classification.
- Package build succeeded. R CMD check --no-tests --no-manual passed syntax, loading, dependencies and documentation checks; retains one non-ASCII portability warning in unrelated R files (no new QUDT R file listed). Tests run separately in the full-suite workers.
- Fresh reviewer final: two Important findings reported above; no further Important/Critical findings. Reviewer did not independently rerun fixes; regression evidence is the implementation run.
- Runtime: updated full app on http://127.0.0.1:18897/ using the existing test workspace; HTTP 200 confirmed. Dedicated synthetic panel preview on port 18898. Original app process was not stopped.
- Implementation and bundled catalogue hashes match the frozen tested snapshot. Unrelated results-navigator changes appeared concurrently in the checkout and were left untouched.
- Handoff: step 2 implemented and ready for user testing at the updated address. Original datasets unchanged; vocabulary interpretations/custom declarations are separate versioned review metadata. No conversions, harmonisation or dimensional suitability checks. Work remains local on feat/unit-source-mapping; no commits, merge, push or publication performed.
