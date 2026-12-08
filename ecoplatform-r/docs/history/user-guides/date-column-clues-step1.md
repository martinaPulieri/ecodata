> Historical interface documentation. The controls described below have been superseded. See the [current date workflow](../../user-guide/date-workflow.md) and [duplicate comparisons](../../user-guide/user-defined-duplicates.md).

# Date-column clues: Step 1

Column candidates now combine header clues with the existing bounded value
screen. A field can be proposed because its header is date-related, because
sampled values look date-like, or because both clues agree. The suggestion's
evidence records that distinction.

Header comparison handles case, spaces, underscores, hyphens and camel case.
Examples include DATA PRELIEVO, eventDate, EVENT_DATE, sampling_date and
samplingDate. Common Italian sampling/analysis names and date tokens are
recognised. Incidental substrings in metadata, geodeticDatum, candidate_id,
database, update_count and data_quality do not by themselves imply a date field.
Existing time-token clues such as time, sampling_time and EventTime remain
provisional candidates; runtime alone is not a time-token match.

A named date column remains a candidate when its values are blank, malformed
or mixed. A column with an uninformative header can still be proposed from its
values. Four-digit numeric values are explicitly described as year-like clues
requiring confirmation of column semantics; they are not assigned a date role.
Several plausible columns and duplicate headers retain separate positional IDs.

All suggestions remain unconfirmed, with no declared date format. Original
headers, values and leading zeros are preserved. Existing confirmed mappings,
descriptor evidence and split-component group handling keep their current rules.

This increment changes backend candidate evidence only. It retains the existing
first-eight-nonblank value sample and shape screening. Distributed sampling and
format-recogniser integration, display/ranking and separate column/format
confirmations belong to the subsequent approved-proposal steps and await their
individual authorisation. No Shiny controls changed in Step 1.
