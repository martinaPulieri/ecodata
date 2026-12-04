# Detailed field-count errors implementation plan

> Approved by the user. Execute inline with test-driven changes.

Goal: identify the first irregular record using physical file line/range, logical data-record number, bounded escaped first-field preview, and expected/found field counts. No source correction, skipping, type conversion or changes to preview/full-read limits.

- [x] Add failing parser and preview/validation/Shiny propagation tests.
- [x] Add an optional record-complete callback with source spans to the shared lexer, preserving default callers. Count CRLF once and quoted newlines as physical lines within a single record.
- [x] Raise a detailed typed field-count error from parse_preview's callback; distinguish header-derived width from first-record width for headerless tables. Keep ordinary downstream diagnostic strings.
- [x] Preserve the plain-ZIP literal-quote proposal branch that currently matches the old error text.
- [x] Verify missing/extra fields, EOF, multiline fields, CR/LF/CRLF, headerless data, bounded/escaped values, unchanged originals, existing archive behaviour, full package suite and the reported dataset. Obtain a fresh read-only review.

Ledger: existing feature checkout and earlier uncommitted changes retained. No commit/push requested. Initial tests reproduced missing detail (38 failures). Implemented error details; focused parser/reader/UI checks passed. Fresh review reproduced an earlier ragged record being masked by a later lexical error; a new regression failed before the callback fix and passed afterward. Re-review found no further defects. Final focused checks: 317 passed. Installed-package smoke reproduced line 159/data record 158/34 expected/35 found on the exact reported dataset with its hash unchanged. Final full suite running.

Final verification: full package suite passed with 3,667 assertions and zero
failures, errors, warnings or skips. Local Shiny preview refreshed on port 8797.

Ruling: validate each completed record through a callback, instead of collecting
location attributes for a post-scan check. This reports the first field-count
error before later lexical errors and avoids storing per-record location arrays.
