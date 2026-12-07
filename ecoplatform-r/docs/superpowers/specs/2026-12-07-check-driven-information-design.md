# Check-driven information review

Approved mock-up: outputs/check-driven-validation.html. Next is navigation only.
Check selection triggers relevant missing-information review. No selected checks
means no preparation worker and no date/geographic/scientific field prompts.

Checks appear first under Validation. Dates alone request date-field/format
inference; linkage requests relationship prerequisites; geography requests its
coordinate fields; duplicates request IDs and optional scientific fields, without
date-format inference. Structure requires source reading but no semantic fields.
Reading/parser/source issues remain common prerequisites for selected checks.

Use the existing supervised preparation worker and immutable configuration
contracts. Explicitly scope its analysis, cache tables/date/linkage preparation
per file/configuration, and enrich only missing capabilities. Hide deselected
sections, retain compatible entered choices, and discard workers/results on
selection or context changes. Run must reject incomplete/stale scope before any
configuration write and still submit only selected check families.

Keep public preparation defaults compatible with existing direct callers.
Scoped clarification review/approval must not reintroduce unselected analysis.
Preserve all current duplicate rules, source data, history and uncommitted work.
No new dependency, commit, push or next feature step.
