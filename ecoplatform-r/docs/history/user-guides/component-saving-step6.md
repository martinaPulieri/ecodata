> Historical interface documentation. See the [current date selection guide](../../user-guide/date-selection-ui.md).

# Saving separate date choices: Step 6

Suggestions remain advisory. Use these columns fills editable fields; manual
overrides become the actual declaration. Confirm the selected columns, then
confirm their numeric component format. Run validation saves these exact choices
in a new configuration revision and starts validation from that frozen revision.

The saved record contains each component role, original column position and
header, declared format, source fingerprint and the two explicit confirmation
events. Duplicate labels remain distinct by position. Month/year declarations
contain only month and year: no day is supplied or inferred. Original values,
including leading zeros, remain text.

Suggestions and their ranks are not automatically saved as approved meanings.
Validation uses the confirmed editable fields and checks every selected row,
including rows outside the up-to-50-row suggestion sample. Pattern matching and
calendar validity stay separate: a numeric 30/02/2020 can match the component
format and still be classified as impossible.

Reopening a saved configuration restores the exact editable component selections
and format. A new run requires fresh separate confirmations. Later edits create
new revisions; existing saved results retain their original source, configuration,
confirmation events and calendar policy.

Step 6 inspected and verified the existing saving implementation. No production
code or persistence schema change was necessary. New end-to-end regression tests
cover the complete suggested-component selection, manual editing, saving,
validation, historical retrieval and reopening path.
