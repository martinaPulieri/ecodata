# Unified Duplicate check and record-ID correction

User authorisation: correct scientific duplicate handling, add a further check to
exact repeated rows, and expose one top-level checkbox named Duplicate check.
Keep all existing uncommitted features and historical results; no commit/push.

One selection runs exact all-column equality, copied-content equality excluding
explicitly confirmed record ID columns, and optional confirmed scientific
comparisons. Record IDs stay in every member's evidence. Copied-content equality
includes blank/NA/NaN text as original content; it is independent of scientific
prerequisites. Emit copied-content groups only when designated IDs differ; exact
subgroups remain separately identifiable and category counts may overlap.

Record IDs are a dedicated selection, separate from sampling/individual context.
Header suggestions require explicit confirmation. They cannot be selected as
scientific context or values. One record-only profile permits copy checking
without mandatory taxon/date/measurement mappings. Other profiles retain time.

Scientific differences in broad taxon/date/place context are not automatically
conflicts. Conflict assessment requires explicitly confirmed observation-unit
context fields; otherwise retain matching candidates and disclose unassessed
context groups, without creating conflict findings. Old saved snapshots retain
their original meaning. New catalogues version the corrected policy.

Results offer a combined Duplicate check view and classification filter, with
saved per-member IDs/originals, whole-group output budgets, coverage and explicit
category overlap. Existing legacy detail kinds remain readable internally.

Tasks: TDD pure copied-content engine and conflict gating; scoped configuration
and confirmation freshness; exact/copy family integration and persisted results;
single-checkbox UI and combined views; synthetic and supplied Groundwater
reproduction, regression suite, installed smoke, independent review and app
refresh. Do not modify the source dataset or silently approve its mappings.
