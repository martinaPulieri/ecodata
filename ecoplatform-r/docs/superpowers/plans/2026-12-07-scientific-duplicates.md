# Scientific-field duplicates within tables: implementation plan

Authority: user approved the proposed within-table scientific comparison step
and requested implementation plus results before further work. Preserve the
uncommitted exact-row increment on feat/exact-repeated-rows; no commit/push.

Goal: confirmed scientific-field comparisons for abundance, biological
measurements and environmental measurements. Compare exact decoded text only.
No cross-table matching, fuzzy matching, normalisation, conversion or deletion.

Design: one comparison per table. Required date and location fields; taxon also
required for biological profiles. One or more value columns support wide data;
measurement/quantity type and unit columns, plus sample/replicate/individual/depth/
method context, distinguish observations when selected. Blank selected fields or
explicitly declared exact missing markers yield insufficient context. Literal NA
is retained unless declared missing. Country-only context is explicitly qualified.

Equal context + equal selected values -> matching group. Equal context + differing
selected values -> conflict group. A matching subgroup may also belong to a
conflict group; summary affected rows is the union, not the sum. No preferred row.
Each group retains per-member source values, compared positions, context and
provenance. Insufficient rows remain inspectable with reasons. Shared output
member budget retains complete groups only and discloses omitted evidence.

Architecture: pure engine; versioned catalogue; append-only saved confirmations
retired permanently after reading-setting edits; worker family; existing SQLite
finding/target persistence and paginated Shiny views. Confirmation is explicit in
Validation, with stale/table/configuration guards; unrelated drafts stay unsaved.

Tasks:
- [x] TDD pure engine: three profiles, wide/long data, exact equality, missing
  context, positional columns, replicates and overlapping match/conflict groups.
- [x] Versioned confirmation service and stale invalidation; managed family,
  saved summary/details, budgets, cancellation, source races and restart tests.
- [x] Shiny confirmation and Run integration, filters, safe per-member evidence,
  no draft leakage and historic exact-row compatibility.
- [x] Real-worker synthetic demo covering all profiles; focused and full suite,
  package validation, independent review, then show result and stop.

Interfaces: find_scientific_duplicates(data, profile, columns, missing_markers,
cancelled) -> matches/conflicts/insufficient/summary; saved comparison metadata
under scientific_duplicate_confirmation; family/detail kind scientific_duplicates.

Ruling: unit/type fields are optional selections because generic/wide tables may
encode them in column definitions. The confirmation explicitly requires reviewing
these and all sampling distinctions; absent metadata limits identity claims.
Ruling: exact missing markers are user supplied; blank/whitespace-only selected
fields always lack context. No automatic NA/null/zero interpretation.

Verification: focused scientific-duplicates and affected workflow tests;
tools/test-step1.R; installed package check and real worker demonstration.

Final evidence: 3,940 source assertions passed, no failures/errors/warnings/skips;
installed-package tests passed. R CMD check retains one pre-existing non-ASCII
portability warning in seven unchanged baseline character sets. Browser summary
and actual result filters verified; demo remains open at localhost:8799. Review
confirmation and bounded-display findings were reproduced and fixed. No later
duplicate step, commit or push was performed. See the verification record.
