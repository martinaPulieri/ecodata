> Historical interface documentation. See the [current date selection guide](../../user-guide/date-selection-ui.md).

# Calendar validity in Shiny: Step 4

Historical Step 4 guide. Step 5 replaces the session-only limitation below;
see [Saved calendar validation results](../../user-guide/calendar-saving-step5.md).

After selecting date fields and confirming their format under Missing information,
use Run validation there or on the Validation tab. Select Date formats and calendar
validity on the Validation tab. Both entry points submit the exact saved revision
and start a separate background calendar assessment. Progress and cancellation are
available while the workspace remains usable.

Under Results, Calendar validity — current session shows counts, coverage,
classification filtering and paginated source rows. Each row retains the original
strings and displays the confirmed format, format result, calendar result,
precision, classification and explanation separately.

Examples with confirmed DD/MM/YYYY:

| Original | Format result | Calendar classification |
| --- | --- | --- |
| blank | Missing | Missing |
| 2020-02-29 | Format mismatch | Format mismatch |
| 30/02/2020 | Matched | Impossible date |
| 29/02/2020 | Matched | Valid date |

Separate month/year and year-only declarations are assessed at their supplied
precision. Valid February 2020 is Valid month/year; 2020 alone is Valid year.
No missing day or month is inferred. A required component blank within a declared
group is Incomplete. Literal NA is retained as source text rather than silently
treated as blank. Gregorian years are restricted to 0001–9999.

Unconfirmed or unsupported assessments and unresolved two-digit years disclose
their limitations. Timestamp and interval checks cover calendar-date components;
time, timezone and interval ordering are outside their scope. Coverage reports
unassessed mappings, source problems and output budget limitations. Cancellation
discards the session assessment instead of presenting partial output as complete.

Calendar assessments are session-only in Step 4. Reloading, closing the session
or restarting Shiny loses them. Historical saved runs have no session assessment;
submit a new run to obtain one. The separately labelled Saved validation results
still contain lexical format recognition only. Durable calendar saving and
versioned result integration are reserved for Step 5, pending user approval.

Original datasets are unchanged. Darwin Core mapping and coordinate conversion
remain part of Harmonisation.
