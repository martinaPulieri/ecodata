# Invisible/control character cleaning verification — 14 December 2026

Approved behavior: only boundary BEL (U+0007) and DEL (U+007F) may be removed from selected descriptive text. Preserve meaningful characters exactly, show excluded issues, and validate a saved child version in the background without refreshing the page.

Implementation:
- Saved STR-05/06/07 findings authorise scope, with record-hash checks, deduplication per cell/header and retention of every source finding ID. The source value must match the saved value. Headers and omitted findings cannot authorise changes.
- The versioned boundary-controls-1.0 rule vetoes internal controls, contextual format characters, tabs/newlines, replacement characters, blank results, numeric/date/time-like representations and protected identifiers/references/codes/date fields. An exclusion probe may inspect surrounding whitespace but never changes output whitespace. Applying selected corrections confirms descriptive-text use and records that assertion in the audit.
- Unicode forms, accents, combining marks, non-Latin text, scientific symbols, punctuation, emoji and all unselected cells remain exact. No normalisation, guessing, word joining, replacement or reconstruction is performed.
- A third Cleaning category uses the existing direct Apply, immutable child creation, exact preview regeneration/hash, worker, progress, quotas, idempotency/recovery, audit, download and further-round services. Source and current tab remain selected while validation runs. Results Clean can also open excluded-only findings; Apply stays disabled when there are no eligible changes.
- Previews show diagnostic tokens and one-based Unicode code-point positions. Exclusions are expanded and paginated. Long displays are bounded with a shortening notice; full values are retained. Plain text runs preserve shaping. Direction controls are tokenised in values, field labels and accessible checkbox names.

Review:
- Independent read-only review found padded numeric/date and partial-date/time exclusion gaps and a bidi field-label issue. The cases were reproduced and fixed; common code fields and accessible labels were also protected. Follow-up review found no Critical or Important issues after the fixes; its remaining accessible-label suggestion was reproduced and corrected.
- New tests cover actual immutable-version writes, exact cell equality outside selected corrections, decomposed Unicode, non-BMP positions, contextual joiners/emoji preservation, headers, code fields, output budgets, idempotency, repeated rounds, forged preview rejection, excluded-only navigation, stale actions and escaped/bounded displays.

Execution evidence:
- Red logs: tmp/control-cleaning-red.log, tmp/control-cleaning-numeric-red.log, tmp/control-cleaning-review-red.log and tmp/control-cleaning-aria-red.log.
- tmp/control-cleaning-final-tests.log: **236 passed, zero failures/errors/warnings/skips**, including **85 character-cleaning assertions** and current Cleaning/report integration. Verification uses isolated snapshots to avoid concurrent editing of the shared checkout. The report toolbar added by another active session is preserved; six feature files match the final snapshot (tmp/control-cleaning-verified-files.json).
- tmp/control-cleaning-final-browser.log: actual browser passed two selected corrections, four exact unchanged exclusions, individual selection, direct action without wizard, no document reload, stable source during validation, complete CSV download and manual Results navigation. Zero JavaScript errors.
- Screenshots inspected: output/control-cleaning-proposals.png, output/control-cleaning-progress.png and output/control-cleaning-complete.png. The latest screenshot includes the integrated report toolbar.
- output/control_characters_example_cleaned.csv contains the complete six-row/three-column demonstration dataset. Hash matches the saved resource: 6d3adb7c56a7f97e185be39be22d02ccc13dc8be0963e1399ac22cdc18db0d4e (255 bytes).

The current review app runs at http://127.0.0.1:18985/ on a disposable example runtime. Original user datasets and existing app runtimes were not changed. No commit, push or merge was performed.

Full regression evidence: tmp/control-cleaning-suite-summary.json records **6,448 passed assertions across all 154 test files**, zero failures/errors/warnings/skips. Four independent groups used the frozen integration baseline; both selected-file manifests and actual result CSVs were checked for complete, non-duplicate coverage. The final explicit-role safeguards were then verified on the final source snapshot with the 236 current-version assertions and a fresh browser run.

The final review also reproduced and corrected an explicit-role gap: malformed coordinate/measurement strings must not become eligible because they look textual. Confirmed coordinate/uncertainty bindings, country/CRS codes, scoped measurement cells, type selectors and lookup keys now take priority. Row masks are precomputed and survive derived versions. Descriptive values outside measurement scopes remain eligible. The three real-declaration regression cases failed with 13 assertions before the guard and passed all 14 afterward (tmp/control-cleaning-role-scope-red.log and tmp/control-cleaning-role-scope-green.log). Final follow-up review found no unresolved Critical, Important or Minor findings.

The initial broad run captured an unfinished concurrent report feature and was superseded. The complete integration snapshots passed report/model/export tests; those earlier missing-function errors are not current failures.

Final feature-file SHA-256 checks matched the tested final snapshot; Git diff whitespace checking and direct checks of untracked feature files passed. Existing apps and user data were preserved.
