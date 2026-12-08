> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Separate date suggestions in Shiny: Step 5

Missing information now shows Suggested separate date columns alongside the date
structure selector, including when Single field(s) is selected. Each ranked group
shows its precision, exact role/column/position bindings, original tuples and row
numbers, sample coverage, evidence explanation and ambiguity warnings. Evidence
ties retain the same rank. Numeric identifiers or measurements may resemble dates;
the intended date meaning still requires review. Search truncation remains visible
even when no groups were retained.

Choose Use these columns beside a full day/month/year or month/year group. This
fills the corresponding editable fields and changes Date structure. It does not
confirm or save anything. All original columns remain available in the manual
selectors; month/year does not invent a day. Empty suggestion lists direct you to
manual date structure/column selection.

The app waits until the browser has applied the selected structure and role values
before allowing confirmation or Run. Pending suggestions survive intervening
redraws. After the fields update, review the columns and select Confirm date
columns. Then review the declared numeric component format and select Confirm
date format. Applying another suggestion (even the same group) starts a new
review; stale confirmation buttons cannot reapprove it. Manual binding edits
invalidate previous approvals and are preserved through unrelated redraws.

Existing saved defaults load for review rather than being replaced by suggestions.
Run validation continues to save the explicitly confirmed editable columns and
formats through the existing workflow. This increment adds no new persistence
contract. Original data, date conversion and calendar/geographic rules are
unchanged. Candidate generation is sampled; full validation checks the selected
data. Later work on saving/testing remains a separate approved step.
