# Separate date suggestions: Step 3 candidate groups

**Authorisation:** Step 2 approved; inspect code and implement Step 3 group
construction only. No staging/commit/push; stop before ranking and Shiny integration.
Approved six-step conversation proposal is the spec.

**Inspection:** Preparation has positional component_header and aligned component_values
clues. The legacy split rule handles exact three-part names only. Add a separate
component_groups result without changing legacy mappings, ranking, UI, confirmations,
saved declarations, date catalogue or calendar checks.

**Design:** New build_date_component_groups(table,fields) constructs month/year
pairs and distinct-column day/month/year extensions within the table. Known header
roles constrain assignments; ambiguous headers retain their alternatives. Excluded
headers never re-enter through numeric values. Unknown headers may supply provisional
roles from sampled values, with an explicit semantics caution. Screen sparse unknown
fields on their own nonblank observations, then assess each proposed group using
aligned source rows; never pair values from different rows.

Match nonempty normalized header contexts exactly (token order independent). For
each context use its own role candidates first, then generic header candidates for
missing roles, then value-only candidates. Never borrow another named family's
components. Generic/value-only groups remain available separately. Named invalid or
incomplete groups remain review candidates; wholly value-only groups require some
aligned complete plausible evidence. No calendar compatibility test or date assembly.

Return stable positional group IDs, original bindings, role evidence, aligned
examples/counts and confirmed=FALSE. Link each month/year pair to compatible full
groups and flag extensions with plausible day evidence; do not score/rank or select.
Search known contexts before generic numeric combinations. Defaults: at most 100
groups and 2,000 inspected combinations; report truncation and manual-review guidance.
Cache per-column nonblank masks and sampled profiles to avoid repeated lexical scans.
Factor shared row-mask sample metadata without changing Step 2 sampling behaviour.

A final bounded generic pass also combines unlabelled candidates with generic
header candidates, so an existing named group cannot hide another numeric group.
It never borrows components from conflicting nonempty named contexts.

- [x] Tests first: full/partial groups, distinct positions, context isolation,
  ambiguity, invalid/incomplete named data, sparse/value-only evidence, aligned
  examples, stable IDs, bounded search and read-only preparation.
- [x] Implement group builder and component_groups preparation metadata only.
- [x] Focused tests, one read-only review, isolated install/smoke and full suite.
- [x] Document results and stop for approval before Step 4; no staging/commit/push.

## Ledger

Baseline: Step 2 full suite passed 3,271 assertions. Preserve all prior uncommitted
approved changes. Group suggestions are not executable declarations or approvals.

Initial tests reproduced missing builder/metadata. Review found no actionable
defect; optional shared-pair coverage was added. Additional checks reproduced an
unlabelled-group omission and duplicate-pool budget false truncation; the bounded
generic pass and search deduplication pass the final new suite of 76 assertions.
Installed package build/smoke pass. Final related suite: 639 assertions passed;
full suite: 3,347 passed, with zero failures, errors, warnings or skips (exit 0).
Logs outside checkout: tmp/component-groups-focused-final.log and
tmp/component-groups-full.log. Git diff --check passed; index empty and HEAD
unchanged. Step 3 complete. Stop for approval before Step 4; no staging/commit/push.
