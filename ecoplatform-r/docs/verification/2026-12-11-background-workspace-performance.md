# Background workspace operations — 11 December 2026

Implemented step 6 of the approved performance plan: move remaining long registration/detection, preview and submission preparation out of Shiny's main process. This stage improves responsiveness; it does not reduce total processing time. Validation families, parser rules, source checks, quotas and saved scientific results are unchanged.

## Implementation

`R/service_workspace_tasks.R` runs the existing services through child-owned repository connections. Workspace registration/detection, save-and-preview, repeated inspection, standalone unit preparation/save and selected-check submission now use this runner. Browser input collection remains in the session; only plain request data and the runtime path cross the process boundary.

Each form has one pending-task lane, duplicate-click protection and a source/configuration/workspace guard. Detection also checks that reading settings and the latest configuration have not changed. Stale responses cannot populate a newly selected source. Read-only jobs can stop when obsolete; history-producing inspections and other writes finish without applying stale UI responses.

Uploads are pinned before returning to Shiny, using a same-volume hard link or an owning copy if links are unavailable. This preserves bytes when session cleanup deletes the temporary upload. The copy fallback can itself block in proportion to file size; it is necessary for ownership across disconnect.

Submission preserves the original observer's draft transformations and service-call sequence. The worker publishes a small queued receipt, then executes validation in the same child. Validation can therefore continue after navigation or session closure. Supervision associates the child with its persistent request ID, including a crash before receipt publication. Existing cancellation, failed-unclaimed handling and interrupted-worker recovery remain active.

An internal repository flag enables pending-run/latest-configuration checks inside the existing submission write transaction. Direct/programmatic submission behavior and idempotent request lookup remain unchanged. Expensive parsing and draft preparation do not hold that transaction.

Production edits: `R/mod_workspace.R`, `R/mod_date_information.R`, `R/mod_unit_information.R`, `R/service_validation.R`, plus the new task service. Existing synchronous service entry points remain available.

## Correctness

- **Full suite: 5,602 assertions across 131 files passed**, with zero failures, errors, warnings or skips. All four regression workers exited successfully.
- **56 new focused assertions** cover pending work, duplicate clicks, stale responses, navigation, disconnect, errors, retained uploads, exact previews/read preparations, real child connections, detection edits, transactional constraints and queued/running crash recovery.
- Existing UI tests use an explicit immediate task scheduler in 50 files to retain their form/persistence coverage. These fixtures replace scheduling only; they execute the real services. Separate tests exercise pending states and real processes.
- **Eight complete submission comparisons matched exactly:** quoted CSV with duplicate headers/Unicode/multiline values, declared ZIP, approved plain ZIP, malformed CSV, saved date selections, unit draft, category draft and saved geographic mappings. The geographic case also passed with an actual pinned synthetic manifest under the workspace's recognised filename.

The comparison oracle preserves the persistence statements from the pre-stage Run checks observer in `tests/fixtures/workspace-reference/submission.R`. Both paths execute through real child-owned connections against cloned repositories. Only generated IDs and timestamps are fixed to isolate nondeterministic provenance. Saved configurations, scientific payloads and every row of `validation_mappings`, `validation_rows`, `validation_checks`, `validation_findings` and `validation_finding_targets` are identical. No rule, finding, diagnostic or source value is normalised away.

A real two-process barrier reproduces the baseline submission race: two requests can queue after concurrent preflight checks. The guarded path queues exactly one and rejects the other. A configuration save between preflight and the write transaction is also rejected.

Independent review identified upload lifetime, stale detection, atomic submission checks and child supervision issues; regression checks and the fix pass addressed them. A reported inspection-cancellation issue had already been addressed by treating inspections as history-producing mutating tasks; its stale-navigation check passes. The reviewer confirmed that the extracted submission sequence retains the original calls and arguments.

## Performance

Synthetic CSV: 50,000 rows, four fields, approximately 1 MB. Values are medians of three alternating synchronous/background measurements on this machine after the regression/comparison jobs finished. Every repetition checked service-value equality. Registration excludes only its newly generated resource IDs and timestamps from that comparison; preview and preparation values match exactly.

| Task | Main-process blocking before | Launch blocking after | Total before | Total after |
|---|---:|---:|---:|---:|
| Registration and detection | 1.15 s | 0.26 s | 1.15 s | 4.54 s |
| Detection proposal | 0.92 s | 0.13 s | 0.92 s | 4.50 s |
| Bounded preview | 0.42 s | 0.10 s | 0.42 s | 3.10 s |
| Full unit-table preparation | 4.77 s | 0.22 s | 4.77 s | 12.27 s |

Foreground launch blocking falls by 77–95%. Background result delivery adds at most 0.06 seconds in these samples. While children worked, the main process completed 44–210 repository/UI-state probes per repetition at a nominal 20 Hz. The longest individual probe was 0.11 seconds; all other task groups' maxima were 0.02 seconds. This is a main-process responsiveness measurement, not a browser/network latency measurement.

Fresh R/package loading and first-use overhead increase total completion time, as the table explicitly shows. This stage is retained for responsive interaction while work runs; it is not a throughput improvement. The services still perform their complete original work. Initial timings collected during the full suite are retained separately and are not used in the table.

The separate 50,000-row preparation memory sample recorded approximately **198 MiB parent baseline**, **202 MiB parent peak**, **277 MiB child peak**, and **472 MiB largest simultaneous parent-plus-child RSS**. The returned preparation occupies 7.26 MiB. These are sampled process working sets, including the loaded R/package runtime, not whole-machine peak memory or a guarantee for larger datasets. Existing table quotas still apply; each form permits one pending task, and additional sessions/workers consume additional memory.

## Reproduction and evidence

From the package source with its R dependencies:

```r
pkgload::load_all(".")
testthat::test_dir("tests/testthat", filter = "^workspace-background$")
```

```text
Rscript --vanilla tools/verify-workspace-background.R <evidence-directory>
Rscript --vanilla tools/benchmark-workspace-background.R <evidence-directory>
```

Workspace evidence is in `tmp/shiny-performance-stage4/`: `before/`, `baseline-package/`, `final-package/`, `progress.md`, focused RED/GREEN logs/results, `final-suite/summary.txt` and worker results, `comparison/`, `comparison-geography-pinned/`, `concurrency.R/.log`, `benchmark-final/summary.csv` and raw timings, `memory.R/.log/.rds`, the scoped existing-file patch and final source hash manifest. The new service's complete source is preserved in the frozen package. `PERF_COMPARISON_ONLY` optionally selects one named result-comparison case.

The existing dirty feature checkout was retained after the worktree-location restriction established in earlier stages. Frozen-source verification prevents concurrent changes from invalidating code fingerprints. No unrelated files were staged or committed. Source-hash checks and scoped whitespace checks confirm the delivered production code matches the verified snapshot.

Changes are local and uncommitted. Restart Shiny using this checkout to load them. No further performance stage has been started.
