# Geographic execution and saved results (Task 3, Step 5)

The current geographic entry flow is described in
[Geodetic Datum registration](geodetic-datum-registration.md). It registers fields
with Run validation, replacing the earlier evidence/checkbox/save step below.

Shiny can run GEO-01 through GEO-09 in the existing background worker and
retrieve the saved results. Original files and values remain unchanged.
Calendar validity remains deferred.

## Run from Shiny

1. Select a source and saved reading configuration. Under **Missing information**,
   review and explicitly save the geographic field confirmation. See
   [Field confirmation](geographic-field-confirmation.md). Country context,
   territorial expectation, country/coast review margins and exact missing-value
   markers can also be edited there. Saving creates a configuration revision
   and opens **Validation**.
2. Under **Validation**, select **Coordinates and geography**. Select linkage
   and/or date recognition only when those families are also wanted. At least
   one family must be selected.
3. Supply the local geographic reference folder containing the exact files in
   the pinned manifest. The field can default from
   `ECODATA_GEOGRAPHIC_REFERENCE_ROOT`. Reference acquisition is separate;
   see [Reference setup](geographic-consistency.md#reference-setup).
4. Select **Run validation**. Submission freezes the saved configuration,
   source identity, rules and small reference manifest. Geometry loading,
   reference verification and scientific assessment happen in the supervised
   worker. Progress and cancellation remain available while other tabs work.
5. Open **Results** and choose the saved run. Historical runs remain selectable.

A blank, unavailable or altered reference folder produces explicit limitations;
independent coordinate checks still run. References are never downloaded during
validation. Country lookup and geometric layers have separate availability.
Cancellation discards partial scientific rows/findings. A source or reference
integrity failure prevents affected checks from being saved as valid passes.

## Read the saved results

- **Geographic rule outcomes** gives independent pass/finding/uncertain/not
  evaluated/not applicable counts for each rule. These overlap across rules
  and must not be added into a unique-row total.
- **Geographic outcomes** under **Show** lists the saved source filename, group,
  row, original coordinate strings, CRS, original country/environment/uncertainty,
  rule reasons, spatial evidence, review margins and limitations. Use **Filter**
  for an outcome; **All outcomes** restores the complete saved population.
- **Findings** supports severity filters, including critical coordinate failures.
  Findings and check details identify their table, group and mapping, including
  distinct groups on the same source row. A potential country/environment mismatch
  is a screening finding, not a correction.
- **Check coverage** distinguishes executed checks and populations that could
  not be assessed. Unknown populations remain unknown rather than becoming zero.
- **Source and configuration provenance** exposes the frozen configuration and
  reference evidence for that run. Rows per page and Page read the saved SQLite
  results without rereading research files or loading current reference geometry.

Only selected check families appear in the summary. Stored results survive
repository reopening and remain historical evidence when current inputs or
reference files become unavailable. Current configuration changes do not rewrite
previous results. The existing SQLite schema version remains 3; no migration is
needed for this integration.

Historical summary labels come from the saved rule dictionaries. Reading earlier
results does not require the current installed geographic catalogues. Missing
saved labels display stable rule IDs. Previously unassigned optional roles remain
unassigned when a confirmed group is reopened for editing.

## Limits and reproducible acceptance

The GEO-1.0 interpretation and coarse-reference limitations still apply. Border,
coast, lake, disputed and historical contexts may remain uncertain. Missing
uncertainty is not zero. Offshore country checks require an explicit territorial
expectation. Large populations of unique coordinates still need workload
benchmarking; a background worker and output quotas do not guarantee throughput.

From the package directory, with the existing R libraries configured:

```powershell
Rscript --vanilla tools/manual-geography-results.R <local-reference-root>
```

This creates a separate synthetic runtime and verifies a real worker, five saved
rows, nine rule summaries/checks, critical finding filtering, source integrity,
pagination and identical retrieval after reopening. Add `--serve` to inspect
that synthetic workspace at `http://127.0.0.1:3876/`. It does not use or overwrite
an existing research runtime.

See the [complete-workflow acceptance matrix](../verification/2026-11-30-geography-workflow.md)
for edge cases, count reconciliation and configuration-isolation checks.
