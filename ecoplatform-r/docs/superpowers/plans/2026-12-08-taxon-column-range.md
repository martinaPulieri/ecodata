# Taxon column range selection

Approved by the user on 2026-12-08. Implement inline in the current feature
checkout; preserve the uncommitted wide-abundance work. No commit/push requested.

Goal: select an inclusive source-column range, exclude assigned metadata, preview
selected/included/excluded columns and counts, preserve individual edits, and
clear taxon selection without changing metadata. No automatic taxon inference.

- [x] Add failing pure range and real Shiny tests before production changes.
- [x] Implement range validation and draft-only UI controls in a focused helper.
- [x] Prevent stale values from being saved before browser acknowledgement and
  invalidate confirmation on bulk actions.
- [x] Verify individual edits remain available after range acknowledgement.
- [x] Run affected tests, full source suite, installed package checks and browser
  verification of 227-column selection, metadata exclusions and Clear.
- [x] Complete independent review, show results and stop for feedback.

Verified: 4,258 full-suite assertions and 22 final range-specific assertions
passed. Browser confirmed 227-column selection, three assigned metadata
exclusions in a mixed range, Clear to zero, unchanged metadata and confirmation
reset. Installed checks pass with the existing portability warning. See
docs/verification/2026-12-08-taxon-column-range.md. No commit/push/merge.
