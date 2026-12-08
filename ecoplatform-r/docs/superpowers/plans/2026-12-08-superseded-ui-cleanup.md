# Superseded UI cleanup plan

Approved scope: remove the previous scientific editor and taxon-range UI, unused
Run/review/refresh/manual-scan handlers and unused version-choice helper; extract
shared duplicate utilities; update tests, examples and stale guides. Keep all
legacy execution APIs, frozen rule catalogues and historical result readers.

Base: main 0aa474311f2960cb1c901315111614c577519b4d. Work inline on
feat/cleanup-superseded-ui. No commit, push or merge is requested for this step.

1. [x] Extract generic comparison context/range and result formatting helpers;
   retain compatibility summary schemas and original JSON hash semantics.
2. [x] Remove superseded editor/handlers and legacy-editor injection. Mount only
   the current editor; use generic bindings and one selected-check Run path.
3. [x] Move useful assertions from deleted UI tests to the current guided flow
   or API-created historical-result fixtures. Preserve engine/API safety tests.
4. [x] Replace obsolete demos with one current comparison example; archive old
   UI guides, update links and current instructions; retain verification history.
5. [x] Run affected tests, full suite, installed-package/worker and browser checks;
   independent read-only review; report removals and retained compatibility.

Evidence before changes: previous full suite 4366 green. Two Run paths existed,
but only date_run was emitted by app_ui. clarify_load is bypassed by selected-check
preparation; refresh has no UI emitter. workspace_version_choices had only one
test caller. init_config is still emitted and must remain. Legacy scientific
execution is reachable through exported APIs and must remain intact.

Review focus: preserve historical rule/receipt hashes, direct scientific APIs,
source-bound Run guards, cancellation/navigation/results, parser/linkage approval
and workspace change polling; do not reduce these tests to existence assertions.

Ledger: helper contract tests failed for missing generic functions before
extraction; new names preserve the original hash/range/result implementations.
Initial compatibility/current suite 79 green; final focused suite 123 green.
Three remaining old refresh assumptions were reproduced, then migrated to actual
cross-connection polling. No production workaround was added for retired inputs.
Independent static review found no significant regression; line-ending hygiene fixed.
Installed worker, current demo and browser run passed. Full suite: 4295 assertions
passed, zero failures/errors/warnings/skips. All 66 checked documentation links
resolve. Registered input integrity and saved compared-table settings remained
unchanged. Final diff whitespace check passes. Work stopped for user review on
feat/cleanup-superseded-ui without committing, pushing or merging.

The user subsequently approved committing, pushing and merging this verified
cleanup to GitHub main. No application changes were introduced after verification.
