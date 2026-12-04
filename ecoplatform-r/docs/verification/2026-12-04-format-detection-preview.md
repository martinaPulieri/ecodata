# Format detection and preview verification — 2026-12-04

- Initial regressions reproduced missing compatible legacy candidates, decimal evidence, unsaved draft behaviour and truthful preview notices. Fixes followed observed failing/passing tests.
- Broader focused parser, inspection, ZIP and Shiny suite:346 assertions passed. Final new workflow file:59 assertions passed, including explicit alternative-delimiter display.
- Fresh review reproduced stale form submission and unsupported archive member metadata suppressing readable tables. Both received failing regressions and fixes. Re-review found no remaining defects; reviewer independently passed58 workflow assertions before the final display assertion was added.
- Complete final package suite: **3,732 passed;0 failed, errors, warnings or skips**. Command: `Rscript --vanilla tools/test-step1.R`; workspace log `tmp/format-detection-full-suite.log`.
- Final isolated package installation and smoke passed: detector1.1, legacy encoding candidates, explicit manual settings,20-row14-column probe preview and unchanged source hashes.
- Probe full-read verification:11,104 rows,14 columns, all values remain character strings. Accents, mixed dot/comma numeric spellings and literal `n.r.` markers remain intact. Automatic legacy candidates require selection; explicit Windows-1252 enables reading.
- The current Groundwater source contains `1.91` in the formerly malformed record; its current full read yields314 rows/34 columns. This task did not correct that source. Both current input hashes were checked before/after the verification run and remained unchanged.
- Live browser demonstrated Detect retaining saved revision5 while displaying an unsaved draft. Selecting Windows-1252 and saving produced reading revision6 with a working20-row14-column probe preview and mixed-decimal evidence. No scientific validation or source repair was run.
- Local platform remains available at http://127.0.0.1:8797. No commit/push performed; changes are on local feature branch feat/format-detection-preview pending user approval.

## Dropdown presentation refinement

- Suggestions now use Suggested/Other optgroups inside the encoding, delimiter and decimal-mark dropdowns, following the date selectors. Removed the separate suggestion panel; compact ambiguity/manual-selection notes remain under each field.
- Original option values and selected settings are preserved. Missing/legacy evidence retains the full manual option list. Unsupported/invalid encoding explanations remain visible beneath Encoding.
- New regressions failed before implementation. Final focused UI/workflow run:136 assertions passed. Complete final package suite: **3,747 passed;0 failed, errors, warnings or skips**, workspace log `tmp/parser-dropdowns-full-suite-final.log`.
- Read-only review found no issues and independently checked option completeness and absent legacy evidence.
- Browser verified Suggested encodings/Other encodings and Suggested decimal marks, with the current Latin-1/comma selections unchanged. No reading configuration or dataset values were saved/modified during this refinement. Live platform retained for review; no commit/push performed.
