# Date selection in Validation

Select Date structure, required date columns and format from the dropdowns.
Suggested columns/formats appear first; all other supported choices remain
available. New formats start with Choose a format, even for unambiguous hints.
Saved choices and manual overrides are restored as editable selections.

Separate day/month/year, month/year and year-only structures require distinct
columns and an explicitly selected numeric component format. Month/year does
not acquire a day. Choose No date fields for tables without dates, including
archive extensions and geography-only data. This opt-out is session-only and
must be chosen again on a later visit.

Select **Date formats and calendar validity** under **Checks to run** to execute
date checks. No family is selected by default. Unselected date drafts do not block
other families and their saved declarations are preserved.

Run validation remains clickable when selections are incomplete so it can report
missing columns/formats. Missing/invalid positions, duplicate component bindings
and incompatible formats are rejected before saving or submitting work.

Suggestion tables, Use these columns actions and confirmation buttons have been
removed. Run saves the selected mapping without inventing historical confirmation
button events. Existing revisions, legacy receipts and historical results remain
readable. Calendar checks and source values are unchanged.

Multiple saved mixed/split groups cannot be edited together in this form. A
warning and Run-time error protect those mappings from partial replacement.
Multiple single-field selections remain supported. Explicit No date fields can
clear mappings when date checks are selected.

This guide supersedes earlier step guides describing tables/confirmation buttons.
