# TRAITS_THES EcoPortal flow plan

**Approved design:** ecoportal-traits-selection-mock.html in this chat. User approved implementation with API key left empty.

**Goal:** lifeStage offers Traits Thesaurus (TRAITS_THES), requested life-stage/all-concept scope, real connection status, and the existing Run checks saving/validation flow.

**Decisions:** Offer the explicitly chosen TRAITS_THES reference from a small configured registry even when the live catalogue is unavailable. Identify this as a configured selection, never a fetched dictionary. Default new lifeStage selections to TRAITS_THES/life_stage; preserve explicitly saved No dictionary decisions. Persist optional scope in vocabulary receipts with legacy compatibility. Keep credentials outside the form. Empty key performs zero requests and cannot produce a membership pass. The exact life-stage concept subset remains pending verification, as labelled in the approved mock. Do not invent root concept URIs or infer membership from a complete broad ontology. Reject unverified TRAITS_THES retrieval even if a key is later supplied until SKOS concept/scope retrieval is verified. Existing general dictionary API remains compatible.

**Files:** category_ecoportal_selection.R for configured reference/scope/default/status helpers; mod_category_information.R for form and collection; reference_ecoportal.R for scoped retrieval guard; service_category_information.R for scope persistence/integrity; ui_category_results.R for saved reference/scope display; tests/testthat/test-ecoportal-flow.R for blank-key flow and guards; manual demonstration on supplied data.

- [x] Failing tests: TRAITS_THES visible/defaulted without a key, scope collection/save/reload, no network, not-assessed membership, valid/invalid scopes and backward compatibility.
- [x] Implement approved form, configured pilot, scoped receipt and truthful availability guards.
- [x] Verify categorical/EcoPortal and shared results rendering from immutable source; independently review.
- [x] Demonstrate on supplied lifeStage dataset; inspect live Shiny UI/results; document verified limits.

**Scope boundary:** No live authentication, private credentials, guessed SKOS concepts or production-vocabulary pass can be verified while the key remains empty. This delivery implements the approved unconfigured state and persists the requested scope for later activation.

**Execution:** New tests initially failed (8 failures, 3 errors), then passed 30
assertions; common Run integration added eight assertions. Final frozen filtered
suite passed 309 assertions with no failures/errors/warnings/skips. Independent
read-only review found no important actionable defect. Actual supplied-data worker
completed_with_limitations on 2,082 rows: 3 value findings plus 1 column-level
membership notice. Source integrity and saved reopen were verified. CUA confirmed
the real form, empty-key badge, TRAITS_THES selection, life_stage scope and Run
saving revision 4 before completing and opening Results. Port 8917 is kept open;
reports are in output/ecoportal-traits-flow. Original data/history and other active
shared changes were preserved; no mixed commit/push.
