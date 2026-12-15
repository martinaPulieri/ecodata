# Guided validation review implementation plan

**Goal:** Implement the approved guided-review mockup in the Validation tab.

**Architecture:** Keep existing source-bound editors mounted. A review controller builds grouped items from the selected checks and current drafts, confirms their signatures, and advances to the next unresolved item. Review confirmation is local; Run checks retains existing persistence and scientific validation.

**Spec:** `C:/Users/tina_/.codex/visualizations/2026/12/09/01a25ac6-cb23-7b60-b30d-acc8486670b5/validation-guided-information-mockup.html`

**Constraints:** Preserve current settings, scientific policies, original source values, immutable Results and preparation progress. Do not commit unrelated changes in this shared dirty checkout.

**Review focus:** context changes invalidate confirmations; edits invalidate only affected items; hidden forms retain drafts; multiple date fields remain separate review items; unselected checks never block Run; reading limitations are visible and do not silently become successful checks.

- [x] Add failing controller tests for progression, edits, context changes and selection removal.
- [x] Implement grouped review model/controller and date draft validation.
- [x] Connect existing editors, review navigation and Run readiness; retain search/error states.
- [x] Test real Shiny flows and run focused existing configuration/information suites.
- [x] Review changes and verify a live multi-check example; capture the implemented UI.

Ruling: Continue in the active checkout on `feat/unit-source-mapping`; it contains the running app and unrelated ongoing work. No branch reset, mass staging or commit.

Verification: 177 checks passed in the preparation/context/category/unit regression suite. The final isolated package passed 165 checks covering guided review, visible date controls, century policies, taxonomy confirmation and duplicate editing. A four-check browser walkthrough confirmed five items and submitted validation; the isolated run completed with expected geographic limitations when no datum/reference was supplied. All eight modified app/code/asset files matched the isolated verified package. An earlier shared-checkout demo correctly rejected result commit because another task changed application code; final verification used `tmp/guided-review-verification-20261214/ecoplatform-r` to avoid that interference.

Review rulings: notify Shiny when native hidden scopes change, keeping editors mounted. Preserve existing scientific scope choices for family editors and disclose that multi-table readiness applies to their configured scope. Advanced century settings remain bound while collapsed so saved policies survive review navigation.
