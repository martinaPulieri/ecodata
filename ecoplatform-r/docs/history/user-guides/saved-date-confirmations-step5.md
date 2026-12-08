> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Saved date columns and formats: Step 5

After confirming the date columns and each format separately, use Run validation.
The app saves a new configuration revision before starting the run. It records
the exact table, original headers, positional columns/component roles and declared
format, including a manual day/month order chosen for ambiguous values.

The saved metadata also records the operator, the actual time and binding of
each separate confirmation, the source byte hash, catalogue version and reviewed
configuration/request. The confirmation buttons alone do not write a revision.
Validation uses a frozen copy of the saved configuration, so later edits do not
change the selections or evidence belonging to an earlier run.

Saved choices reload as editable drafts in Missing information. Review and confirm
them separately for the next run. Suggestions never become confirmations merely
because they were displayed or a format was proposed.

Updating one table replaces its selected mappings and confirmation records while
preserving saved selections for untouched tables. Deselected fields are removed
from the new revision. When clearing the final date selection during a geography-only
run, its mappings and confirmation records are removed in that same revision.
Earlier revisions retain their complete history. Unreadable tables are not silently
replaced by the date save action.

Before saving, the service checks current source headers and parser bindings with
a bounded lexical read, alongside source integrity and configuration context.
This verifies the column references; it does not validate all date values. Full
format/calendar validation continues to inspect every selected row.

Older configurations and programmatic declarations remain usable. When separate
confirmation events were never recorded, the app does not invent them retroactively.
No source values are rewritten or converted.
