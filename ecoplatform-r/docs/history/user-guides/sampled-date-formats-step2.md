> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Date-format suggestions from sampled values: Step 2

Format recognition now examines values independently of the column name. A date
column can have any label, including an empty or unfamiliar label. Header clues
remain separate evidence for nominating columns; the example header names are
not a whitelist.

The shared recogniser uses up to 50 nonblank observations, evenly distributed
through the nonblank rows and including their first and last observations.
Shorter columns use all their nonblank observations. Repeated observations count
separately, while matching repeated strings is cached within the sample. Original
strings, 1-based data-row numbers, three distinct examples and sample counts are
retained for later display. Blank whitespace is skipped for sampling; literal
NA and whitespace surrounding a nonblank value remain source text.

The existing format catalogue recognises full dates, month/year, year-only,
timestamps, supported intervals and two-digit-year forms. A format suggestion
requires every sampled observation to support it. Ambiguous values such as
03/04/2011 retain both possible orders. Month-position evidence can distinguish
an order; it does not certify calendar validity. For example, 30/02/2020 still
supports the day/month/year shape and remains subject to calendar validation.

Mixed data retains the observed formats and unmatched counts without choosing a
single format. Recognition counts each observation once even when it matches
several patterns. Unsupported values do not become date evidence merely because
they resemble a loose date shape. A date-related header can still nominate a
malformed or empty column for manual review.

This changes backend suggestion evidence only. Manual choices and existing
confirmation controls remain available. Suggestions do not confirm a column or
format, write a declaration, or replace validation of every selected row. A
sample can miss an error; full-column validation still detects it. The existing
reader still parses the table: only format matching is bounded by the sample.
Display/ranking and separate column/format confirmation await later steps.

This supersedes the first-eight-value shape screen described in the Step 1
guide. No additional formats or coordinate rules were introduced.
