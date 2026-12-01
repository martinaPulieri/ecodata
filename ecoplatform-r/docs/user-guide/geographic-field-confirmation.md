# Geographic field confirmation (Task 3, Step 2)

Current interface: the approved 1 December update replaces the separate
confirmation/save controls with [Geodetic Datum registration and Run validation](geodetic-datum-registration.md).
The Step 2 description below records the earlier workflow.

This step records how geographic fields should be interpreted. It does not
check coordinate values, infer a CRS, perform spatial overlays or change data.
Calendar validity remains deferred.

## In Shiny

1. Select the active source/file and its latest reading configuration. Save and
   generate a preview, inspect the table, then select **Next**.
2. Under **Missing information**, find **Geographic field confirmation** and
   choose the source table. Only completely readable tables can be confirmed.
3. Choose the number of coordinate groups (up to 20 in the interface). Use
   different group labels for sampling and analysis locations, for example.
   Within each group, assign distinct latitude and longitude columns. Optional
   roles are country name, country code, environment, horizontal uncertainty
   in metres, and per-record CRS. Column positions distinguish duplicate headers.
4. Review suggested assignments. Header and Darwin Core descriptor suggestions
   are evidence only; nothing is confirmed by merely opening the form.
5. Explicitly choose a CRS declaration: unknown/not supplied, a documented value
   for the group, or a per-record column. Provide evidence or a reason it is
   unknown. Selecting a named CRS records the declaration; it does not certify
   that the coordinates conform to it. Table constants and per-record CRS are
   mutually exclusive in this increment; no fallback overrides row declarations.
6. If mapping an environment field, supply the exact source strings that mean
   marine and terrestrial. No free-text interpretation or species-based inference
   occurs. Supply field-confirmation evidence for each group.
7. Tick the explicit confirmation checkbox and select **Save geographic
   confirmation**. A new configuration revision is created. Only the selected
   table's groups are replaced; groups on other tables remain intact.

To clear a table's groups, set the number to zero and explicitly confirm/save.
Previous revisions remain available. A saved declaration records its operator,
timestamp, base revision, table schema, role positions, CRS and evidence.

Geographic saving selects a new configuration and invalidates the old prepared
form. To reopen it, return to Data and configuration, generate a preview for the
new revision and select Next. Save geography before drafting date selections;
unsaved date controls are reset when the selected configuration changes. Saved
date declarations and existing linkage configuration are preserved.

## Invalidated or stale selections

Changes to a resource's parser or ordinary-ZIP reading settings mark its saved
geographic groups stale. Reverting those settings does not automatically revive
the old confirmation. Review the new preview and confirm again. Switching source,
file or configuration gives a separate form context; old clicks cannot confirm a
different table. Historical/stale configuration writes and remove/restore cycles
are rejected. Saved original revisions remain unchanged.

Field confirmation is available independently of selecting a date field.
Steps 3 and 4 provide [Coordinate checks](coordinate-checks.md) and
[Geographic consistency](geographic-consistency.md). Step 5 adds the geographic
family to Run validation; see [Shiny execution and saved results](geography-shiny-results.md).

## Reproducible synthetic acceptance

From the package directory with the project's existing R libraries configured:

```powershell
& 'C:/Program Files/R/R-4.4.3/bin/Rscript.exe' --vanilla tools/manual-geographic-information.R
```

The script uses a new temporary local runtime, synthetic coordinates and a
per-record datum field. It verifies append-only confirmation, source integrity,
absence of validation runs and identical retrieval after reopening SQLite.
Add `--serve` to inspect the synthetic application at http://127.0.0.1:3875.
It does not use or alter an existing working runtime.

The reusable API is `prepare_geographic_information()` followed by
`save_geographic_declarations(..., confirmed=TRUE)`. Positions in API declarations
are zero-based, as in the existing mapping contracts. The Shiny interface uses
the existing positional column-choice convention. APIs require the latest active
configuration and explicit source-table replacements when clearing groups.
