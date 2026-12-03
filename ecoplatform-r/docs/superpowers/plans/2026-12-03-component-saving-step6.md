# Component suggestions: Step 6 saving and testing

Approved conversation spec: inspect existing code; complete saving/testing of
confirmed separate date suggestions. No staging, commit or push; stop for approval.
Baseline: 3,476 assertions passed. Feature checkout feat/partial-split-dates,
HEAD 37f82e024ece2cf2efe4065294eb7b9642bd40b4. Preserve all earlier changes.

Inspection: save_date_declarations already takes editable positional roles and
exact pattern IDs, rereads authoritative schema/parser, verifies source integrity,
matches separate confirmation receipts and saves immutable configuration revisions.
date_selection_snapshot retains unaffected mappings/receipts. Run freezes the
saved configuration, source fingerprint and calendar rules; new sessions reload
saved bindings as unconfirmed drafts. Suggestion scores/IDs are not executable
date declarations and must not override manual choices.

Ruling: reuse the existing saving contract, with no new suggestion-provenance
schema or dependency. This step is integration verification unless a regression
exposes missing behavior; do not manufacture a production change to make tests red.
Tests exercise actual Shiny actions and real save/validation engines; replace only
background process launch with synchronous execution for deterministic assertions.

- [x] Add end-to-end component-saving tests: deliberate alternate/duplicate-label
  assignments and manual override; full/partial precision and original values;
  separate confirmation/save gate; repeat Run idempotency; frozen results after
  later edits; reopen/reload unconfirmed; unsampled impossible date checked on all
  rows; source/actor/schema mismatch rejected without revision.
- [x] Run tests against existing code; diagnose/fix only demonstrated gaps.
- [x] One fresh read-only review; isolated install/smoke; real-browser save/worker
  check with synthetic data; complete related/full regression verification.
- [x] Document results and verify empty index/unchanged HEAD; stop for approval.

## Ledger

Pre-flight: ranked groups feed editable UI roles; session receipts cover those
roles; saver accepts roles/patterns rather than a hidden candidate ID; frozen
configuration feeds the real worker. Existing interfaces line up. No new public
API or durable confirmation format is required.

Initial integration run: 51 assertions passed, zero failures/errors/warnings/skips.
No production gap demonstrated; no production file edits in this step.
Fresh read-only review found no Critical or missing-saving issue. Reopening
coverage feedback was regraded as a required exact-role/independent-confirmation
check: added explicit restored day/month positions and columns_confirmed FALSE;
also isolated no-write assertions at each gated click. No new behavior added.
Ruling: this verification step strengthens tests around the existing contract;
passing on first execution is expected and is not a feature implementation TDD cycle.
Final related suite: 1,029 assertions passed (56 new saving assertions), zero
failures/errors/warnings/skips, exit 0. Isolated installation/smoke passed,
including actual source integrity and frozen receipt inspection for both real
browser-triggered full/partial runs. Browser reload preserved results and restored
editable fields unconfirmed. Final full suite: **3,532 assertions passed**, zero
failures, errors, warnings or skips, exit 0. Log outside checkout:
tmp/component-saving-full.log. Git diff --check passed (existing line-ending
advisories only); empty index, unchanged HEAD37f82e0. No production changes were
needed in Step 6. Task complete; no staging, commit or push, and stop for approval
before any further work.
