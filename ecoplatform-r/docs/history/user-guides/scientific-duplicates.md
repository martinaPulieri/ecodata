> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Scientific-field duplicate candidates

The current workspace uses [user-defined duplicate comparisons](../../user-guide/user-defined-duplicates.md).
This document describes historical scientific comparisons and the compatible
programmatic interface; saved results retain these definitions.

## Sample context and automatic content

For new wide-abundance settings, **Sample context + all remaining content** is
the default comparison approach. Confirm the sample-defining date, location,
coordinates, replica, unit and other available distinctions, then confirm only
administrative row IDs for exclusion. Different selected replicas remain distinct.
Sample identifiers that distinguish real observations belong in context, not IDs.

The preview shows three complete lists: sample context, excluded administrative
IDs and remaining content. Every non-ID source column is accounted for once.
No taxon selection is required: remaining content includes all abundances, notes
and unassigned metadata. Context uses the selected spatial fallback policy and
is not compared a second time as content. The Venezia mapping gives seven source
context columns, one excluded _id, and 228 remaining columns (227 taxa plus the
unused STAZIONE field).

Same context and identical recorded content produce a duplicate candidate.
Differing content is a possible conflict only when the selected context was
explicitly confirmed to identify one sample. Missing essential context or wholly
missing content is insufficient. Partly missing content is compared literally
and disclosed: blanks stay distinct from zero, and equal blanks do not establish
equal underlying measurements. Missing/value differences are reported as
incomplete-content differences, not assumed numeric disagreements.

Existing manual configurations remain **Custom scientific fields (advanced)**,
with their original missing-value rules and range controls. They are never
silently converted. Changing the approach or context requires reconfirmation;
hidden manual selectors cannot alter automatic comparison or block its Run.
Original values, old saved results and historical rule snapshots stay unchanged.

After saving a preview, select Next to open Validation. Select
**Duplicate check** under Checks to run to prepare its fields. Date-format
inference is not requested by duplicate comparisons. Choose a table
and an abundance, biological measurement or environmental measurement profile.
Only one comparison per table is supported in this increment.

Select date/time and location fields; biological profiles also require one taxon
field. Date components and locality evidence can span multiple columns. Select one or
more abundance/measurement value columns. Wide tables compare the selected value
columns together; long tables can select a measurement type field. Select unit,
quantity type and sample, replicate, individual, depth or method fields whenever
they distinguish observations. Type/unit/context fields define the comparison
context; different selected units or types are not compared as the same context.
No unit conversion or cross-unit equivalence assessment is performed.

**Latitude column** and **Longitude column** are optional dedicated fields;
select one of each together, alongside the locality/station/country fields.
Optionally select a per-record **Coordinate datum column**. Do not select the
same coordinate columns again under locality. Review and confirm these fields
before running: header names never silently become approved selections.

When both records have latitude and longitude, those values must agree exactly
alongside locality and the other selected scientific fields. Known selected
datums must also agree. When either record lacks latitude or longitude, the
spatial comparison falls back to locality and reports **Less precise: locality
only**. A missing selected datum retains the coordinate comparison and is flagged
as uncertain reference information. If no coordinate fields are selected,
scientific matches likewise have locality-only spatial evidence.

Blank/whitespace and the operator's declared markers count as missing; zero is
retained as a coordinate. Numeric spellings such as 1 and 1.0 remain distinct.
This check performs no rounding, distance tolerance, coordinate validation or
CRS transformation. Existing geographic checks assess coordinate validity.

Precise and less-precise candidate groups can overlap. A row with unknown
coordinates may be a candidate for either of two known sites, but does not
merge those different known sites into one group. Read the **Precision** column
and count unique affected rows rather than adding group memberships. Candidate
expansion is capped at one million member entries per grouping pass; exceeding
it fails the scientific family explicitly without retaining partial findings.
The saved-detail budget still retains whole finding groups only.

Catalogue 1.3 freezes this coordinate/fallback policy. Earlier snapshots remain
readable and are labelled when spatial precision was not recorded.

**Time fields** is an optional separate component for every profile. Select a
time column or split hour/minute/second columns to distinguish observations at
different times on the same date. Selected times are compared exactly as text:
`08:00`, `8:00`, `08:00Z` and `08:00+00:00` remain distinct. Blank selected times
or declared missing markers produce insufficient information. Leaving Time empty
retains date-only behavior. If a column already contains a combined timestamp,
select it once under Date and leave Time empty. A column cannot be reused under
both roles. Changing Time fields invalidates the previous checkbox approval.
Catalogue 1.1 records this optional component; old snapshots remain readable.

Column choices use source positions, including repeated headers. Administrative
IDs have a dedicated administrative Record ID selection for copied-content
comparison. Do not select an administrative ID as scientific context: changed-ID
copies would then be separated. An ID cannot serve both roles. Retain true
specimen/sample/replicate IDs as context when they distinguish observations. Review
all sampling distinctions and units, then tick the confirmation checkbox. Any
change to profile, fields, missing markers or location precision invalidates that
approval and requires checking the box again. Run validation saves these choices
in a new append-only configuration and runs only the selected check families.
Unselected date/geographic/scientific drafts are not saved. Other tables with
current saved comparisons are assessed independently; unconfigured tables are
explicitly not assessed. Revisit and confirm a table to change its comparison.

Only enable conflict assessment when the selected context identifies one
observation unit, and explicitly confirm that statement. Without that declaration,
matching candidates are still reported, but shared-context groups with differing
measurements are counted as unassessed rather than labelled conflicts. This avoids
treating distinct individuals sharing taxon/date/place as contradictory records.
Catalogue 1.2 records this policy; historical snapshots keep their original meaning.

Under Results, select **Duplicate check** and filter:

| Outcome | Meaning |
|---|---|
| Matching scientific information | Selected context and selected values agree exactly. |
| Conflicting values | Explicitly confirmed observation-unit context agrees, but selected abundance or measurement text differs. |
| Insufficient selected information | At least one selected field is blank or a declared missing marker; the row was excluded from matching. |

These are candidates for review, not confirmed observation identity or numeric
contradiction. `5`, `5.0` and ` 5` remain different. Source dates, names and units
are neither normalised nor interpreted for equivalence. Country-only location is
marked as coarse evidence; equal country/date/taxon values do not prove one site.
Missing sampling/type/unit metadata is not invented.

Blank and whitespace-only essential selected fields are insufficient. Missing
coordinate fields use the fallback described above. Additional
markers are exact strings supplied by the operator, one per line. Literal NA,
zero and other placeholders remain values unless explicitly declared missing.
Only missing essential selected fields exclude a row; unselected fields remain available
as source evidence and do not silently become part of the comparison key.

A matching subgroup can also belong to a larger conflict group. Matching-group
and conflicting-group members can therefore overlap. **Unique affected rows**
counts their union; insufficient rows are separate. Additional copies counts
matching subgroup size minus one, without selecting a preferred record.

Each retained finding contains every member's original row values, logical source
row numbers, selected roles/positions, comparison confirmation, differing source
columns and missing selected columns. SQL-backed filters and pagination read saved
evidence rather than current files. The display caps row numbers at 100, source
member previews at 10, selected/missing/differing field previews at 20, and each
value preview at 256 Unicode characters. Full retained evidence stays saved.

The output budget is shared across tables and counts finding member rows. Whole
groups only are saved; matching and conflicting memberships consume budget
separately where they overlap. Detection counts are retained when details are
omitted. Existing full-read quotas still apply; partial reads have unknown total
population and never certify the rest of the table.

Changing reading settings retires existing scientific confirmations. Reverting
settings or replaying historical metadata does not revive retired approvals; a
fresh confirmation is required. Already queued runs retain their frozen original
configuration, and saved results remain interpretable after later changes.

Run tools/manual-scientific-duplicates.R for the reproducible 19-row synthetic
example. It produces 4 matching groups, 3 conflict groups, 11 unique affected rows
and 3 insufficient rows. The abundance, biological and environmental tables have
2/1/1 matching groups respectively. All full-row comparisons have zero groups
because source IDs differ. No sources are deleted, merged or modified.

Cross-table/cross-dataset matching, fuzzy matching, normalisation, unit conversion,
preferred-record selection and review-decision actions remain later work.
# Wide-format abundance

Under **Duplicate check**, choose **Abundance**, then **Wide: taxa in columns**.
Select all taxon abundance columns; their source headers identify taxa. No
scientific-name column is required. Confirm the date, locality/station, replica,
unit and any other fields that distinguish samples. Select replica fields, or
explicitly declare that the table has no replica information. Different selected
replicas always remain distinct, even when every abundance is identical. Missing
replica information is disclosed in saved results rather than inferred.

Select unit columns or enter one constant unit. Raw counts and aggregate density
remain separate. Optional coordinates may be latitude/longitude or projected X/Y,
with a reference column or constant CRS declaration. Projected values are compared
as exact text, without conversion. Missing coordinate pairs use locality alone
and are marked less precise; unspecified references are flagged separately.

A match requires the same confirmed sample identity and every selected taxon
value. Differing values are possible conflicts only when sample identity was
explicitly confirmed. Missing essential identity or any selected abundance is
insufficient; zero is a value, not missing information. No numeric, date, unit or
taxonomic normalization occurs. Blank or repeated selected taxon headers require
disambiguation; the app never silently merges taxon columns.

Saved results retain original rows, IDs, replica/unit context and all selected
taxon values. Compact conflict displays prioritize differing taxa. All selected
taxa participate even when the display shows only a subset. Nothing is pivoted,
aggregated, corrected or deleted from the source. Earlier long-format settings
and saved rule versions retain their original meaning.

### Select taxon columns in bulk

In Wide abundance, choose the **First taxon column** and **Last taxon column**,
then **Apply range**. The range includes both endpoints and replaces the current
taxon selection. Assigned ID, date/time, location, replica, unit/type, context
and active coordinate fields are excluded. Review the selected count and expand
the selected/included/excluded lists before confirming the settings. Unassigned
columns are not automatically recognized as taxa; choose the appropriate block.

For the Venezia table, Abra alba through Venerupis aurea selects all 227 taxa.
You can still add or remove individual columns afterward. **Clear selection**
empties only the taxon selection and retains the other field mappings. Apply and
Clear invalidate the previous confirmation and never save configuration or run
validation themselves. Wait for the selection update, review it, then confirm
the settings before Run validation. Reversed or missing endpoints are rejected.
