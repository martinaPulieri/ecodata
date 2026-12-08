> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Exact repeated rows

Under Validation, select **Duplicate check**, then
**Run validation**. No taxon, date or location mapping is required. Only selected
checks run. Unselected date/geographic drafts are not saved by this check.

Under Results, select **Duplicate check**, with the **Exact repeated rows** filter. Each finding represents one
group and includes every retained member's logical source-row number (starting
at 1 after the header), table and identical source values. All group members count
as affected rows. Additional copies counts group size minus one; it does not
choose a preferred record or recommend deletion. Groups and source-bound targets
are saved with the exact input/configuration/rule context and survive restart.

Comparison is within each table, across every decoded source column in original
position, including source IDs. Case, spaces, leading zeros, numeric spelling,
empty text and literal NA remain distinct. Duplicate column headers do not hide
columns. Parser quoting syntax is not a cell value: quoted and unquoted text
that decode to the same value compare equally. No date/number/unit conversion or
Unicode normalisation is performed. Blank fields compare as exact text; equal
rows do not prove the same ecological observation when sampling context is absent.

Each table uses the existing full-read quotas (50 MiB, 1,000,000 data rows,
5,000,000 decoded fields). Coverage reports unknown population for partial reads
and explicitly identifies unreadable or unapproved parser settings. Counts refer
to assessed rows only. A complete run with repeated rows is not a scientific pass.

The saved-detail budget counts member rows shared across tables. Only complete
groups that fit the remaining budget are retained; detection counts still include
all groups found in assessed rows. Omitted group/member counts are visible.
The display shows up to 100 row numbers and 20 columns per group, with 256 Unicode
characters per displayed value; full retained group evidence remains in storage.

To also find copied content with changed IDs, select the administrative record ID
columns under Duplicate check settings and explicitly confirm the settings.
Headers such as eventID are suggestions only: decide whether the ID labels rows or
distinguishes real observations. All non-ID columns must match literally, including
blank fields and NA/NaN text. At least one content column must remain. Groups with
identical IDs appear only as exact repeated rows; groups whose IDs differ appear
as copied content. Mixed groups can overlap exact subgroups. The summary gives
the distinct row count across exact and copied content, so do not sum category
counts. Copied evidence preserves every member's original ID and source values.

Choose **No scientific comparison** for record checks without taxon/date/value
mappings. Scientific profiles provide the optional additional check described in
the scientific comparison guide. No source records are changed, deleted or
merged, and no cross-table/cross-dataset comparison is performed.

Manual example: run tools/manual-exact-duplicates.R. Its 10 synthetic rows produce
2 groups (rows 1/2 and 4/5/6), 5 affected rows and 3 additional copies. A different
source ID, whitespace, numeric spelling, empty text and literal NA do not create
additional matches. Use ECODATA_EXACT_DEMO_ROOT for a new non-synchronised local
runtime path; an existing path is rejected to preserve previous demonstrations.
