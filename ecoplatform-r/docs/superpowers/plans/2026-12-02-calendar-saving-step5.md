# Calendar results saving Step 5 implementation plan

**Goal:** Save calendar assessments with exact source/configuration/rule context,
and show saved summaries and paginated classifications after reload/restart.

**Spec:** Approved CAL-1.0 policy section 8 and the user's Step 5 authorisation.
Steps 1–4 are approved. No commits/pushes; stop before further steps.

**Inspection:** Generic immutable validation mappings/rows already support another
family. The managed worker atomically commits payload, normalised details and
terminal event, with cancellation and source/code integrity checks. Step 4 uses a
second session-owned worker and unsaved data frames. The existing lexical service
and its contracts must remain usable independently and historical results readable.

**Architecture:** Pin calendar-rules-1.0 (CAL-1.0, core 0.2) at submission for new
date runs. Derive a separate calendar family from the lexical family's exact
original rows and confirmed declarations in the same managed worker. Store it via
the existing immutable tables in the same final transaction. No schema migration.
Use versioned calendar rows/evaluations and validation-run-1.1 for enabled runs.
Replace the transient UI/controller with SQL-backed saved summaries/details;
the single app-owned worker owns progress/cancellation and survives browser exit.
Older frozen requests without a calendar snapshot execute as lexical-only; never
backfill or reinterpret historical results. Direct run_date_validation stays lexical.

**Ruling:** Use the existing generic family storage instead of adding tables or
embedding calendar data inside lexical row contracts. This keeps both dimensions
independent, preserves lexical contracts and reuses atomic finalisation. Calendar
policy is frozen per run rather than requiring users to reconfirm unchanged formats.

- [x] Tests first: frozen policy, saved original values/precision/verdicts,
  reopen/removal/config changes, pagination/filtering, legacy no-backfill,
  disabled prerequisites, budgets, cancellation, integrity and rollback.
- [x] Implement pinned rules, managed calendar family and atomic persistence;
  add SQL query kind and small saved summaries without loading the full payload.
- [x] Replace session-only Shiny path; test both Run buttons and a fresh session,
  historical messages, filters, pagination, progress and saved rule provenance.
- [x] Read-only review, regression suite, isolated install/worker smoke and live
  Shiny reload acceptance. Document evidence, leave uncommitted, stop for approval.

**Review focus:** Prevent calendar verdicts for disabled/failed lexical checks;
drop calendar rows when source integrity fails; cancellation must discard both
families atomically; retrieval cannot depend on current rules/input; older runs
must not acquire calendar results. No conversion, harmonisation or performance
expansion in this step.
