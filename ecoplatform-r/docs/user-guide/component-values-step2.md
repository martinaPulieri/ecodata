# Separate date suggestions: sampled component values, Step 2

Preparation now records sampled value evidence alongside each component-header
clue. Fields share up to 50 deterministic, distributed source rows, including the
first and last eligible rows. A row is eligible when any supplied field is nonblank.
During table preparation all fields share this sample, independently of labels;
later group assessment can reuse the same helper on a selected subset of fields.

Missing parts remain in their original rows. For example, a missing day in row 2
is retained beside row 2's month/year; values from different rows are never paired.
Metadata records original 1-based data-row numbers, sampled/eligible/population
counts and sample-only scope. All-blank rows can fall outside this eligible sample.

Each field records blank/nonblank sample counts and, for day/month/year, counts
of supported numeric shapes, plausible ranges, range conflicts and unsupported
values. Shapes follow the existing split patterns: one/two digits for day/month,
four digits for year. Range clues use day 1–31, month 1–12 and year 1–9999 without
assuming a recent century. Leading zeros are retained.

Values entirely between 1 and 12 remain compatible with both day and month.
Mixed/unsupported values and range conflicts remain visible; header clues are not
discarded because values are invalid. Literal NA, textual months, signs, decimals
and whitespace surrounding nonblank values are not silently converted or repaired.
Two-digit years are not expanded. Numeric values can be identifiers or measures,
so role semantics still require confirmation.

These are component clues, not calendar verdicts: 30 is a plausible day component
even when another column contains February. No date is assembled, no missing part
is invented, and no role, group, format or confirmation is assigned. Full validation
still checks every selected row, including errors outside the sample.

This step changes backend metadata only. Candidate-group building/ranking and
Shiny integration remain later steps requiring approval. Existing single-column
suggestions, manual split selections, saving and scientific validation retain their
current behaviour.
