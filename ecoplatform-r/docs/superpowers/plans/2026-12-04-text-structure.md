# Text structure validation implementation plan

**Goal:** Add the user-approved optional whitespace/special-character check while
allowing accented letters, combining accents, scientific symbols and punctuation.

**Architecture:** A pure vectorised scanner uses a versioned rule catalogue. A
separate structural family reads exact saved tables and emits typed header/cell
findings without date/geographic mappings. Reuse background workers, cancellation,
atomic SQLite results, progress, pagination and the existing explicit Run button.
Freeze the structural catalogue only for selected structural runs. No source edits,
normalisation, external lookup, new dependency or database migration.

**Approved rules:** edge whitespace; repeated internal ASCII spaces; whitespace-only
text; unusual whitespace; invisible/control characters; replacement character.
Embedded tabs/CR/LF inside quoted values are informational. Delimiters, record
separators and file-start encoding BOMs belong to parsing and are not field findings.
Whitespace-only text gets its own diagnostic rather than duplicate edge/space rules.
All findings are warnings or information; this check does not declare scientific
values invalid. Empty data strings/literal NA are not reclassified as missing.

## Task 1: policy, scanner and contracts
- [x] Observe failing tests for allowed Unicode/punctuation, each rule, positions,
  visible evidence, header/cell identities, duplicate headers and non-mutation.
- [x] Add inst/rules/text-structure-1.0.json and R/validation_text_structure.R.
  Batch vector matching; bound character-position evidence while retaining originals.

## Task 2: execution and persistence
- [x] Add failing structure-only/mixed-run, frozen-rule, pagination/reopen, limits,
  cancellation, unreadable-sibling and source-integrity regressions.
- [x] Add R/service_structure_execution.R. Scan real headers and all decoded cells
  within existing reader limits; distinguish evaluated population from retained
  finding detail limits. Count unique affected headers/cells separately from findings.
- [x] Extend submission/dispatch, final source invalidation, persistence and queries
  for structure. Header targets have their own locators, never invented data rows.
  Existing SQLite JSON/family columns suffice; preserve old run compatibility.

## Task 3: UI and acceptance
- [x] Add an unchecked Text structure family; structure-only does not collect dates
  or geography. Show structural summaries, paginated findings, visible characters,
  code points and exact file/member/column/header-or-row locations.
- [x] Verify unrelated families and their counts remain independent. Test escaping,
  Results auto-selection, full scan beyond preview, parser boundaries and coverage.
- [x] Review the change, run appropriate regressions, verify a synthetic browser
  workflow, document the policy/limitations and reload the app. No commit/push
  unless subsequently authorised.

Review focus: Unicode code-point offsets on Windows; quoted multiline fields;
duplicate/blank headers and headerless tables; limited output with exact counts;
unreadable/sibling sources and cancellation without accepted partial findings.

Completion evidence: 94 new structural assertions and 3,567 full-suite assertions
passed without failures/errors/warnings/skips. Fresh review's display-cap finding
was reproduced and fixed. Isolated installation/smoke and actual synthetic browser
workflow passed; source values and existing unrelated checks retained. See
docs/verification/2026-12-04-text-structure.md.
