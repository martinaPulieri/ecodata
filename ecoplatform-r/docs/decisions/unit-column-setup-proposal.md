# Explicit unit-column setup — approved and implemented

## Reproduced problem

The current setup's Measurement value fields picker contains every column. It does not assign separate value/unit roles. Selecting measurementValue and measurementUnit creates two measurements; the unit column is treated as a measured value. Trying to use that same column as its unit source then produces `Unit and value columns must be distinct`. The separate unit-source picker currently appears later in the measurement review box. Evidence: workspace tmp/diagnose-unit-column.log, from a disposable two-column CSV and real Shiny module.

## Proposed setup

Choose dataset shape before assigning columns. Column-role assignments must be explicit, not inferred from selecting several items in one list.

For a long dataset (one observation/measurement per row), show separate selectors for measurement-type column (optional), measurement-value column, and unit column. Example: measurementType / measurementValue / measurementUnit. Display a same-row preview of type, original value and original unit. With type selected, create one review item per distinct type in that same table; otherwise one item for the value field. Unit columns never become separate measurements.

For a wide dataset, show a pairing table with one row per selected measurement: value field, where its unit is recorded, and unit column when relevant. Each measurement can use a different unit column; several measurements may explicitly share one unit column. Header/metadata/inline sources remain available. Units and measurement-type/code fields are suggested as non-value roles, with an explicit override for unusual datasets rather than hard exclusions based only on names.

Before Start review, show the pairings and sample original rows. Require distinct value and unit roles, validate column identities, and do not silently fill blank units or prefer one of multiple unit candidates. Scope pairing by registered table/member and measurement type. After setup, retain the approved single review box, arrows, progress and draft persistence. Editing a pairing requires association confirmation again. Source data remains unchanged.

The user approved this approach and requested implementation. This changes setup only; automatic QUDT execution remains in Run checks and findings remain in Results. The setup now has explicit roles, previews and an Edit pairings flow. Saved mixed layouts restore one coherent value/type cohort; unselected fields and prior revisions are retained.
