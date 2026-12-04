# Format detection and preview improvements

Approved user plan: improve the existing detector and reading form; preserve original bytes and decoded values. Do not commit or push without further approval. Execute inline with failing/passing regression tests and final review.

- [x] Add legacy encoding candidates, preserving ambiguity and requiring confirmation. Continue separator analysis only when a usable decoding is known or candidate decodings agree.
- [x] Use current form settings and preserve explicit manual choices. Make Detect format a context-bound draft; Save and generate preview persists it and the evidence.
- [x] Assess quote-aware separators and decimal conventions independently. Mixed marks and thousands-ambiguous representations require a choice. Do not coerce values or missing markers.
- [x] Correct preview notices for ready/limited/unreadable outcomes; show attempted settings and corrective action. Preserve per-resource limitations and clear stale previews.
- [x] Version new detection evidence, retain legacy snapshots/API compatibility, and verify both reported datasets plus relevant/full regression suites.
- [x] Refresh and show the platform, leaving the feature branch uncommitted pending approval.

Implementation scope: parser_detection.R, focused pure detection helpers if needed, mod_workspace.R and focused UI helpers, existing inspection service/reader integration, tests and user documentation. Existing redetect_configuration API remains a deliberate saving API for compatibility; the browser Detect button will use draft analysis instead.

Ruling: work in the existing dedicated development checkout on local branch feat/format-detection-preview; no worktree or publication is needed. Baseline main was verified with 3,667 assertions immediately before this task.

Ruling: compatible legacy encodings never replace an unresolved encoding automatically. Delimiter/decimal evidence may be assessed using an identical candidate decoding, while the UI still requires explicit encoding selection and save confirmation.

Ledger: initial regressions failed for missing candidates, decimal evidence, draft behaviour and truthful notices. New regressions also reproduced the public redetection API overwriting confirmed manual choices. Fixes passed focused suites. Fresh review reproduced stale-control submission and unsupported archive member metadata suppressing readable siblings; both received failing regressions and fixes. Re-review found no remaining defects and independently passed 58 new assertions. A final display regression verified conflicting delimiter alternatives remain visible (new workflow total59 green). Broader focused suite346 green before this final one-line display improvement. Full suite currently running against final source.

Dataset checks: probe reads11,104 rows/14 columns with accents, n.r. and dot/comma spellings preserved. The current Groundwater source contains the corrected 1.91 at the former bad row and reads314 rows/34 columns; no source files were changed by this task. Both hashes were checked before/after verification.

Live browser: selected Windows-1252 in the existing probe form, Detect left revision5 unchanged and displayed an unsaved draft with mixed decimal evidence. Save and generate preview created reading revision6 and rendered20 rows/14 columns. No scientific validation was run, no source values corrected. The live tab is visible and retained for review. No commit/push performed.

Ruling: add a generation-specific form token whenever detection rerenders the controls, rejecting stale Save/Detect events until the new draft binds. Global archive safety failures still reject the archive, while per-member interpretation failures become explicit unavailable outcomes.

Final verification: full package suite passed3,732 assertions with zero failures,
errors, warnings or skips. Final installed-package smoke passed. Live platform
remains open on the probe preview. Changes remain uncommitted on
feat/format-detection-preview; user approval is required before commit/push.

User-requested UI refinement: replace the standalone suggestion/evidence box with
Suggested/Other groups inside the existing dropdowns, following the date column
and date format pattern. Preserve selected values, all manual options and compact
field-level ambiguity notes. New regressions failed before implementation;135
focused assertions passed afterward. No detection engine/data changes required.

Final dropdown refinement verification: preserved unsupported-encoding field
explanations after a failing regression; final focused136 green, complete suite
3,747 green with zero failures/errors/warnings/skips. Live dropdown groups shown
with manual selections unchanged. Changes remain uncommitted pending approval.
