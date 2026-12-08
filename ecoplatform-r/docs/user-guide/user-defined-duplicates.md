# User-defined duplicate comparisons

Select Duplicate check in Validation. Add as many named comparisons as needed.
Choose Selected columns (one or several) or Entire row. Every selected value
must match in the same rows; comparisons run independently within each table.
The entire row includes IDs. No scientific profile or context field is required.

Search the column picker, select all, clear the selection, or apply an inclusive
column range. No metadata or IDs are automatically excluded. To compare all
content except an ID, select all and deselect that column. Display record IDs
only controls evidence shown in results; it never changes the comparison.

Keep replica columns selected when different replicas must remain distinct.
The editor gives a notice when a header looks like a replica field and it is
not selected. A single-column check still intentionally reports repeated values
across replicas if that is what the user chooses.

Values compare literally: case, spaces, zero, literal NA, date spellings and
coordinate representations are not converted. There is no implicit geographic
fallback or scientific conflict inference. Blank policies are per comparison:

- Compare literally and flag (default): partial blanks participate literally;
  result evidence discloses matching members containing selected blanks.
- Skip rows with a selected blank: rows containing any selected blank are
  reported as missing comparison data instead.

All-blank selected keys are always missing comparison data, never matching
groups. Blank includes empty or whitespace-only fields for this missingness
decision; nonempty selected values are never trimmed for matching.

Run saves the definitions and exact source/parser snapshot, then executes only
these comparisons. Remove a comparison to omit it. No implicit entire-row or
scientific comparison runs alongside the list. Empty lists, empty selections,
duplicate names and stale selections are rejected before saving. Changing a
file or reading settings requires a new review; stale positions are not reused.

Results contain a summary per comparison, matched row numbers and original
values, optional source IDs, missing-data details and omitted-group counts.
The overall unique affected-row count takes the union of matching rows across
comparisons; per-comparison counts may overlap. Finding a repeated selected
value does not prove that the entire records describe one observation.

Source files are never altered and no preferred record is chosen or removed.
Historical exact/copied/scientific results keep their original definitions.
