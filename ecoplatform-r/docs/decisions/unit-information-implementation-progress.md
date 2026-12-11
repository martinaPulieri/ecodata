# Execution ledger — unit-source mapping plan, 8 December 2026

Approved: one measurement box, arrows, independent drafts and review progress; unit-source discovery and traceable mappings only. Consistency and conversion deferred.

Plan: workspace docs/superpowers/plans/2026-12-08-unit-source-mapping.md.

Ruling: use the existing clean application checkout on feature branch feat/unit-source-mapping rather than create another checkout. The root workspace holds the proposal while application code lives in tmp/ecodata-publish. No changes were present when the feature branch was created. No merge or push is authorised.

Pre-flight: tasks 1–3 share the mapping contract; constructor, resolution and persistence use zero-based source positions and the existing schema/reading identities. Task 3 uses its own preparation entry point so unit mapping can run without selecting a validation family.

Baseline: default sandbox cannot read the existing user R dependency library; rerunning with R_LIBS_USER pointing to the existing 4.4 library and approved library access.

Task 1/2: tests written first for mapping scope, proposals, source adapters, overlapping evidence, immutable save and stale confirmations.

Task 1: complete — positional contracts, append-only persistence and stale-reading/schema inheritance verified with SQLite round-trip tests.

Task 2: complete — header/column/inline/metadata/dictionary/manual/unknown/dimensionless adapters, descriptor defaults and overlapping evidence verified with synthetic row-level expectations. No semantic unit catalogue or conversion introduced.

Task 3: complete — one measurement box, arrows, independent source drafts, reviewed-measurement progress, long-table grouping, additional declarations, shared fields and row scopes verified with Shiny testServer.

Independent review: a fresh read-only reviewer examined the whole feature. Its important findings were reproduced and fixed with regression tests: update-list false confirmations/dropped drafts; omitted saved fields/long-table scope; shared declaration duplication and rewritten provenance; resource-boundary leakage; metadata-row rebinding and linked-schema selections; missing overlapping evidence; revival of stale payloads; invalid metadata row locators; ambiguous inline values overwritten as missing. Added qualifier, registered-excerpt provenance and consistent column numbering as part of the same review pass.

Focused verification: tools/test-unit-information.R — 121 assertions passed, 0 failures/errors/warnings. Synthetic acceptance: 6 measurement fields, 7 declarations and 18 row/field outcomes with source hashes unchanged and zero validation runs.

Ruling: metadata tables and code dictionaries link only within the registered source version; README/PDF prose uses explicit referenced excerpts — this binds immutable evidence without adding an arbitrary-document parser. Cross-version linking remains outside this increment.

Ruling: preparation uses the existing bounded full-table reader after an explicit Load measurement fields action, separate from executable check families — this avoids introducing a unit-validation family before consistency checks exist. Large supported sources can occupy the session while preparation runs.

9 December handoff verification: source/resources/tests/API docs matched the frozen final snapshot byte for byte. A fresh handoff run passed all 121 focused assertions with zero failures, errors, warnings or skips. Installed-package smoke passed for exported constructors, saving/resolution and the Shiny UI. R CMD build and loading/syntax/documentation checks passed; R CMD check --no-tests --no-manual reports the existing non-ASCII-code warning in pre-existing source files only. New R files use Unicode escapes.

Live browser verification passed for arrow navigation, draft restoration, review invalidation, update-list behaviour, confirmation and saving. The refreshed current-source app is running on port 8796 against the same test workspace, with Revision 3 and its saved associations restored. No additional application data was created during today's browser check.

Task 4: complete — all 96 project test files executed against the immutable final snapshot in four isolated R workers. Result: 4,416 passed assertions; zero failures, errors, warnings or skipped tests. Evidence: workspace tmp/unit-final-regression-2026-12-09/summary.txt, test-file-inventory.txt and worker logs/results. No source edits occurred during the final verification. Earlier source-checkout runs overlapped code edits and were superseded; they are not the handoff verification result.

Final status: step 1 is ready for user testing in the refreshed Shiny instance at http://127.0.0.1:8796/. Unit consistency checks and conversions remain deferred. Work remains local on feat/unit-source-mapping; no merge or push was performed.
