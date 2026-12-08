# Separate date columns with partial precision

After generating the preview, select **Next** to open Validation. Select
**Date formats and calendar validity** under **Checks to run**, then choose a
**Date structure**:

| Date structure | Columns to select | Supplied precision |
|---|---|---|
| Separate day, month and year | Day, month, year | Day |
| Separate month and year | Month, year | Month |
| Year only | Year | Year |

Select **Run validation** to register the assignments and run the checks. The
button requires a column for each selected component, with distinct columns for
different components. Saved assignments reopen with the corresponding structure
and selectors. Single-field dates continue to use **Single field(s)**.

Month and day components accept one or two digits; year components require four
digits. Original strings, including zero padding, remain unchanged. The system
does not add a day or month, assemble dates, or assess calendar validity.

For month/year, a row with both components supplied can be recognised without a
day. A blank month or year is **incomplete**; both blank is **missing**. For year
only, a blank year is **missing**. Empty or whitespace-only values count as blank;
text such as `NA` remains text and is unrecognised. The **Precision** column in
saved date details records `month` or `year` for these new component groups.

New guided declarations use `date-patterns-1.3` and `lexical-dates-1.2`. Earlier
catalogues and existing saved records retain their original definitions. R
callers can use `new_date_mapping()` with `columns = c(month = 1, year = 0)` and
`declared_pattern = "split-month-year"`, or `columns = c(year = 0)` and
`declared_pattern = "split-year"`. Positions are zero-based; select
`pattern_version = "date-patterns-1.3"` in the validation specification.
