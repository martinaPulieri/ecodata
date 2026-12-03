# Component group ranking: Step 4 implementation plan

Approved spec: conversation proposal, Step 4 only. No commit/push; preserve
existing uncommitted changes and stop before Shiny integration.
Existing feature checkout: feat/partial-split-dates, HEAD 37f82e0.

Add R/date_component_ranking.R with rank_date_component_groups(result).
Consume existing groups/evidence/limits without rescanning or changing bindings.
Attach ranked groups to preparation through one wrapping call. Leave the builder,
single-column ranking, UI, confirmations, saving and validation rules unchanged.

Evidence tiers: clear header roles with aligned support; mixed/ambiguous header
roles with aligned support; headers with conflicting/no complete evidence;
values only. Keep invalid named candidates. Within tiers prefer supported full
extensions over their linked partial options, then compare aligned support ratios.
Standalone month/year candidates receive no precision penalty. A full extension
requires complete aligned support and no component conflicts to demote its pair.
Ties share evidence rank; positional order is display-only, never a choice.
Expose explanations, competing IDs, warnings and incomplete-search status.

- [x] Write and run failing tests for approved cases.
- [x] Add helper/preparation metadata and run focused tests.
- [x] One fresh read-only review, installed package smoke and full regression suite.
- [x] Record verification; stop for approval, no staging/commit/push.

## Ledger

Baseline full suite: 3,347 assertions passed. Pre-flight: builder output includes
aligned sample counts, per-role header/value evidence, full/partial links and
search limits; preparation and ranking share that contract without source writes.
Ruling: use dense evidence ranks plus separate display_order; equal ranks do not
imply equivalent semantics. Position ordering must not resolve ambiguity.
Ruling: prefer supported full precision before support ratio within an evidence
tier only for linked partial alternatives; standalone partials are not penalised.
Conflicting or incomplete full groups cannot suppress a valid partial candidate.

New tests reproduced absent ranking and unranked preparation before code was added.
61 new assertions pass; 700 related regression assertions pass, zero failures,
errors, warnings or skips. Initial related command failed before R ran due to
Windows pipe parsing; script-file rerun passed. Isolated installation/smoke pass.
Fresh read-only review found no Critical/Important/Minor issues and independently
probed reversed inputs, conflicting/mixed full evidence and missingness.
Final: Ruling: review excludes prior approved builder/checkout changes and later
UI/save/validator behaviour — scope is ranking metadata; parent regression suite
checks compatibility. Installed smoke/full suite remain parent's verification.
Final: Ruling: real-world semantic correctness is not inferred — user confirmation
remains required; ranked clues cannot establish that numeric measures are dates.
Full suite completed: 3,408 assertions passed, zero failures, errors, warnings
or skips; tools/test-step1.R exited 0. No R/rule edits during the run. Logs outside
checkout: tmp/component-ranking-*.log. Task complete; stop before Step 5.
Git diff --check passed (prior line-ending advisories only); empty index and
unchanged HEAD 37f82e024ece2cf2efe4065294eb7b9642bd40b4. No staging, commit or push.
