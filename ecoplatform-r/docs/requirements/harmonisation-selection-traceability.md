# Validation-to-harmonisation selection

Source: Functional_Requirements_Structured_RF01_RF36.pdf, RF16 (page 13), RF19 (page 14), RF24/RF26 (pages 17–18), open cross-module contracts (page 34). User approved the multi-dataset selection mockup and the Continue navigation on 14 December 2026.

| Requirement / approved behaviour | Implementation | Evidence |
|---|---|---|
| Select one or more datasets; one version per dataset; keep related resources together | `service_harmonisation_selection.R`, `mod_harmonisation_selection.R` | `test-harmonisation-selection.R`, `test-harmonisation-shiny.R`; real browser flow |
| Continue opens the separate Harmonisation main page after saving | `mod_workspace.R` parent navigation callback; selection module Continue handler | Shiny navigation callback test and Chrome active-page assertion |
| RF16: proceeding does not require reviewing all findings | Readiness uses execution/configuration/technical source state, not finding severity or review counts | Original source with saved findings is selected successfully; no general review-completion guard |
| RF16 / RF19: preserve validation baselines separately from selection decisions and original data | Append-only schema v4 selection receipts; exact source/configuration/run hashes and foreign keys | Restart, immutability, unchanged inputs and source-integrity tests |
| Preserve validation coverage and provide a baseline for later RF24 comparison | Saved mapping coverage and result/frozen hashes in each selected input; no automatic scientific correction | Coverage details on both pages; exact baseline persistence tests |
| Prevent stale actions and silently substituted versions/subsets | Context tokens, fresh Continue activation IDs, transactional recheck of all inputs | Changed configuration, queued run, removed/corrupted input, spoofed identity, repeated-choice and repeated-integrity tests |
| Keep RF24/RF26 integration eligibility separate | No integration gate is inferred from validation findings | Warnings may proceed; no integration or transformation execution added |

This increment does not complete all of RF16 (general review-decision management remains separate), RF17–RF23 transformation engines or RF24/RF26 quality/integration eligibility. It implements the approved dataset-selection and persistent handoff boundary.
