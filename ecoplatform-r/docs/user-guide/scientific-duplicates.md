# Legacy scientific duplicate APIs and saved results

The current app uses [user-defined duplicate comparisons](user-defined-duplicates.md).
The former scientific-profile, sample-context and taxon-range editors have been
removed. Current comparisons do not require scientific fields.

## Retained execution interfaces

`find_scientific_duplicates()` and `save_scientific_duplicate_declarations()`
remain available. Managed validation can still explicitly select the
`scientific_duplicates` family through `submit_validation_run()`. Existing wide
abundance and automatic sample-content declarations retain their original rules,
including replica distinctions, missing-value handling and coordinate fallback.
Only confirmed source-bound declarations execute. Parser/source changes do not
silently revive stale scientific approvals.

The legacy exact/copied-content APIs also remain supported. These compatibility
interfaces do not depend on the removed Shiny editor. The current Duplicate check
checkbox selects the user-defined comparisons family only.

## Historical results

Previously saved exact, copied-content and scientific results keep their original
classifications, rule snapshots, spatial precision and row/ID evidence. Results
and History render those saved records without running the retired interface or
converting old definitions into user-defined comparisons. Missing reference or
sampling context retains the uncertainty recorded by the historical policy.

See the [archived interface guide](../history/user-guides/scientific-duplicates.md)
for the earlier screens and detailed historical comparison behavior. Use
`tools/manual-user-duplicates.R` for a current-workflow demonstration.
