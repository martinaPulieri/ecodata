> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Ranked date columns in Shiny: Step 3

After saving the reading configuration and generating a preview, select Next.
Under Missing information, each readable table using Single field(s) now shows
Suggested date columns before the Date field selector.

Each suggestion shows its rank, original column header and positional ID,
header/value evidence, sampled format clues and three distinct original values
with 1-based data-row numbers. Fewer examples appear when the sample has fewer
distinct values. Counts show both how many sampled values matched a supported
format and how many non-empty values were sampled from the column. Format
matches describe source shape; they do not establish calendar validity.

The ranking uses the following order:

1. Both a date-related header and sampled date-shaped values.
2. Sampled date-shaped values beyond bare four-digit years.
3. A date-related header alone, including malformed or empty named fields.
4. Bare year-like values without a date-related header, with a semantics caution.

Within each group, greater sample support ranks first, followed by matched
observation count and source column order for ties. Ambiguous day/month order
does not lower a column's rank. The example header names are not a whitelist:
unfamiliar or blank labels can be suggested from their values. Blank and duplicate
headers retain distinct positional IDs.

The Date field picker groups ranked suggestions first and all other columns
second. Every column remains selectable, including columns with no recognised
values. When no columns are suggested, the screen explicitly offers manual
selection. A suggestion never selects a column automatically. Existing saved
selections and manual format overrides remain editable.

Selecting a column displays the existing format controls. For ambiguous values
such as 03/04/2011 the screen retains both orders and leaves the format unchosen.
Separate column/format confirmation controls belong to Step 4 and are not added
here. The existing Run validation action remains the confirmation/save boundary.
Split day/month/year, month/year and year-only structures keep their existing
selectors.

Suggestion evidence uses Step 2's distributed sample of at most 50 non-empty
observations; validation still checks every selected row. Original headers,
values, source bytes, calendar rules and geographic rules remain unchanged.
