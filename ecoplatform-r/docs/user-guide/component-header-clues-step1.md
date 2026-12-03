# Separate date suggestions: component header clues, Step 1

Preparation now records provisional day, month and year clues for each column.
Names are compared across case, spaces, punctuation, underscores and camel/acronym
case. Examples include sampling_day, samplingMonth, eventYear, DATA PRELIEVO GIORNO
and unfamiliar_project_year. Context words such as sampling and analysis remain
available for later grouping; these examples are not a whitelist of full labels.

The helper recognises English/Italian component terms, common French/Spanish
labels and component abbreviations such as DD, MM, GG and YYYY. Accent comparison
uses a normalized copy. The original source header, zero-based position and text
values remain exact, including duplicate/blank labels and leading zeros.

Day-of-month and month-of-year phrases indicate one role, including variants with
the article 'the'. Headers naming weekday, day-of-year, Julian day, duration,
elapsed time, age or counts do not supply calendar-component roles. Incidental
substrings such as holiday, yearbook and geodeticDatum do not match. Single-letter
labels are left unresolved.

Headers containing several components retain all matching roles and an ambiguity
flag. Abbreviations such as MM can also refer to physical units, so a header clue
alone never assigns a date role or confirms a field. Context and values must be
considered in subsequent steps.

This increment adds backend metadata only. It does not construct/rank groups,
populate the split-date selectors, assess sampled component values or change any
format/confirmation/save/validation behaviour. Those remain later approved-plan
steps requiring individual authorisation.
