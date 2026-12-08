# Entire-row duplicate comparisons

In Validation, select Duplicate check and keep or add a comparison with Compare
set to Entire row. Name the comparison, review its blank-value policy and select
Run validation. Every source column is compared, including record IDs. No
scientific profile or context field is required.

For new runs, Results lists the comparison by name under Matching selected values.
Groups include logical data-row numbers starting at one after the header, optional
displayed IDs and original source values. An ID selected for display is still
compared if it is part of the entire row.

To compare content while ignoring an administrative ID, choose Selected columns,
select all columns, then deselect that ID. Keep replica, sample, date, location and
other distinguishing fields selected when they must keep observations separate.

The default blank policy compares partial blanks literally and flags them;
all-blank comparison keys are reported separately as missing comparison data.
The alternative skips any row containing a selected blank. Case, whitespace,
numeric/date spellings and literal NA are never normalized. Source files are not
changed and no row is selected for deletion.

Read [user-defined comparisons](user-defined-duplicates.md) for all settings.
Run `Rscript --vanilla tools/manual-user-duplicates.R` for the six-row example.

## Historical and programmatic checks

The exact/copied-content execution APIs remain available with their original
policies. Historical results retain the Exact repeated rows and Copied content
classifications and are not reinterpreted as new comparisons. Frozen rules,
coverage limits and original row evidence remain readable. The previous interface
is documented in the [historical guide](../history/user-guides/exact-repeated-rows.md).
