# Date Century Policy Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline execution. The user approved the plan and final mockup and explicitly requested implementation.

**Goal:** Assess two-digit years using an explicit per-field policy while preserving source values.

**Architecture:** Extend date mappings with an optional, validated century policy; absence means Unspecified for backwards compatibility. Freeze the mapping in configuration/run snapshots and introduce calendar-rules-1.1 without modifying the historical catalogue. Shiny collects and restores the per-field policy alongside its existing format.

**Tech stack:** R, Shiny, SQLite, testthat.

**Spec:** Approved chat plan and date-century-policy.html mockup: Unspecified default; Fixed century; Explicit cutoff (00–cutoff in 2000, remaining years in 1900); Date format beside Date field; Century range beside Century policy; no Interpretation preview.

## Constraints and review focus

- Preserve original strings, headers, source bytes, precision and historical saved results.
- Missing/unconfirmed/mismatched values never bypass the calendar prerequisite gates.
- Invalid policies fail before configuration/operation writes; only YY formats accept an explicit policy.
- Policies belong to individual mapped fields and must survive reload, changing formats, and ordinary reactive updates.
- Keep unrelated concurrent edits in this shared feature checkout. No commit, push or app restart is requested.

## Tasks

- [x] Add failing contract/calendar tests for unspecified, fixed 1900/2000, cutoff 49, 00/99, leap-century differences, invalid inputs and unchanged source values.
- [x] Add validated policy helpers and optional mapping/checker arguments. Resolve years only in temporary calendar components, record original/resolved year and policy, and version new calendar runs.
- [x] Add failing persistence/run tests. Carry declarations through save, frozen runs, result details and exports; preserve legacy mapping signatures when no policy exists.
- [x] Add failing Shiny tests for the default, restoring saved policy, collecting edits, invalid-policy rejection and adjacent controls. Implement stable per-field controls and responsive layout.
- [x] Run focused tests and the whole test suite; inspect the date-only diff and document results.

## Execution record

Active source: tmp/ecodata-publish/ecoplatform-r. This existing feature checkout contains ongoing changes from other chats; edits are restricted to date code and exact shared-file hunks. R dependencies require access to the user's existing R library.

2026-12-10: Independent read-only review found invalid draft reset during field-selection rebuilds and a direct-checker applicability inconsistency. Both were reproduced with failing tests and fixed. All 87 century-policy assertions pass, including saving through Run checks, restoring policies, preserving inactive/invalid drafts, leap centuries and historical CAL-1.0 output.

Installed-package smoke passes against a task-specific library: fixed-century and cutoff assessment, Unspecified default, saved calendar-rules-1.1 output and byte-for-byte source preservation. Full regression runs 115 test files in four isolated R processes against tmp/century-policy-final-verification/ecoplatform-r; evidence is in tmp/century-policy-regression-2026-12-10. An earlier live-checkout regression overlapped source edits and is not the final regression evidence.

Final verification: 5,050 passing assertions across all 115 test files, with no failures, errors, warnings or skips after affected-file reruns. Seven legacy workflow test files were updated to select checks before Next, matching the current app flow without weakening assertions. The unit-overview Shiny file was separately rerun against its newer concurrent implementation. The date implementation remained unchanged during these reruns. See ecoplatform-r/docs/verification/2026-12-10-date-century-policy.md for provenance.
