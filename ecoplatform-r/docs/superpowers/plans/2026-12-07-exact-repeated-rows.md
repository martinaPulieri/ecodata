# Exact repeated-row check: approved first increment

Authority: user approved the duplicate brainstorming plan and authorised only
the exact repeated-row step, with results shown before any later increment.

Goal: add an optional RF11 check comparing every decoded source field by column
position within each table. Include source IDs; exclude application storage
metadata, which is not part of the parsed table. Original files/configurations
remain unchanged. Equal values are evidence of repeated rows, not proof of the
same ecological observation.

Approach: reuse the existing managed background validation pipeline, frozen
catalogues and SQLite finding/target tables. No migration or new dependency.
Scientific-field comparisons, identifier-only checks, cross-table comparisons,
normalisation, fuzzy matching, unit conversion, review actions and deletion are
outside this increment.

Implementation tasks:
- [x] Pure exact-row engine with collision-free positional keys and cancellation.
- [x] Managed duplicates family; complete group evidence and row/group counts.
- [x] Optional Shiny selection, paginated groups, summaries and saved provenance.
- [x] Synthetic acceptance, source preservation/restart/cancellation checks,
  regression suite, package check, independent review and visible demonstration.

Final evidence: 3,828 source assertions passed with zero failures/errors/warnings/
skips. Installed-package tests passed; R CMD check reported one pre-existing
non-ASCII portability warning (same characters in the same seven baseline files).
Live demo is available; visual browser acceptance was blocked by computer-use
restrictions, so demonstration evidence is the real worker and automated Shiny
views. See docs/verification/2026-12-07-exact-repeated-rows.md.

Interfaces: find_exact_repeated_rows(data, cancelled) returns groups and summary;
run_duplicate_family(repo, frozen, limits, cancelled, progress) returns mappings,
checks and findings compatible with existing persistence. query_validation_details
accepts kind=duplicates; get_validation_summary adds duplicate_counts.

Review focus: raw separator collisions; missing/whitespace/numeric text equality;
source IDs and duplicate headers; large groups and output budgets; partial reads,
parser approval, cancellation, source races and independent tables/families.

Ruling: first increment is within-table only; cross-table comparison requires
the explicitly mapped schemas in the approved later plan. Cost: copies in separate
tables are not detected in this step and the UI discloses that scope.
Ruling: output budget counts member rows across tables and saves whole groups
only. Cost: an oversized group may have summary counts but no saved member details;
omitted groups/members are explicit and a larger-budget run can retain them.

Review correction: the initial growing row keys took 26 seconds on two rows and
40,000 columns. A manual performance regression failed its 10-second bound.
Replaced them with integer partition refinement using bounded two-integer keys.
This retains collision-free equality without quadratic work in table width.

Verification: tools/test-step1.R; tools/check-step1.R; focused exact-duplicates
tests; tools/manual-exact-duplicates.R for an inspectable synthetic demonstration.
No commit, push or later duplicate-check increment before showing the result.
