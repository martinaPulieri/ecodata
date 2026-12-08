> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Confirm date columns and formats separately: Step 4

Under Missing information, select one or more Date field columns, then use
Confirm date column (or Confirm date columns). This accepts only the positional
column assignments. It does not accept a suggested date format.

For every selected field, review the original examples and choose the intended
format. Use its separate Confirm date format button. For 03/04/2011 the day/month
order remains ambiguous: column confirmation leaves the format unchosen, and
format confirmation stays disabled until a format is selected.

When using separate day/month/year, month/year or year-only components, first
confirm the component column assignments, then confirm the displayed numeric
component format. Supplied precision is preserved; no missing component is
invented.

Run validation requires both stages for every selected readable date table and
each selected field. Suggested formats and previously saved choices are editable
drafts until confirmed for this workflow. All columns remain manually selectable.

Changing column assignments or date structure clears both stages. Changing a
format clears that field's format confirmation while retaining column confirmation.
Changing a value away and back still requires reconfirmation. Changing the source,
configuration, preparation request or operator clears the relevant confirmations.

The confirmation actions themselves do not save a revision or start validation.
Run validation saves the confirmed choices and performs the existing format and
calendar checks over all selected rows. Source values remain unchanged. Current
confirmation state lasts only for this session; durable confirmation audit details
are deferred to Step 5.

Geography-only runs do not require date confirmations when no date fields are
selected. Unreadable tables retain their existing reading limitations and are
skipped by this date-confirmation guard, so stale hidden choices cannot block
other readable tables.
