# Calendar checks: core API (Steps 2 and 3)

Steps 2 and 3 add the standalone R checker `check_date_calendar()`.
It does not enable calendar assessment in Shiny, change existing lexical-only
runners, or rewrite saved runs. Partial-precision calendar assessment is now
available; see the [Step 3 guide](calendar-partial-step3.md). Shiny and saved-result
integration require later approval.

```r
out <- check_date_calendar(
  list(value = "30/02/2020"),
  declared_pattern = "dmy-slash",
  confirmed = TRUE
)
out[c("format_status", "calendar_status", "classification", "explanation")]
# matched; invalid; impossible_date; February 2020 has 29 days.
```

The checker uses the exact selected pattern from `date-patterns-1.3` by default;
an earlier immutable catalogue can be selected explicitly. Without explicit
confirmation, nonblank values receive no calendar verdict. It does not choose
another date order when the selected order produces an impossible date.

| Input with confirmed DD/MM/YYYY | Format status | Calendar status |
|---|---|---|
| Empty/whitespace only | missing | not_assessed |
| `2020-02-29` | mismatch | not_assessed |
| `30/02/2020` | matched | invalid |
| `29/02/2019` | matched | invalid |
| `29/02/2020` | matched | valid |

For complete separate fields, use named original strings and the corresponding
pattern. Physical column order is irrelevant once roles are assigned:

```r
check_date_calendar(
  list(year = "2020", day = "30", month = "02"),
  declared_pattern = "split-numeric",
  confirmed = TRUE
)
```

Some selected components blank means `incomplete`; all blank means `missing`.
Missing required field assignments are a structure prerequisite failure instead.
Literal `NA` remains text, and nonblank outer whitespace is not removed.

Calendar checking uses Gregorian years 0001–9999, month lengths and leap-century
rules. Temporary numeric components appear separately from retained original
strings. No source date is corrected, replaced or assembled using Date/POSIXct.

Timestamp results identify `scope = timestamp_date` and validate only their date
portion. A `valid_date_component` classification does not validate the time or
timezone. Interval results retain separate start/end date assessments; even when
both date components are valid, interval ordering remains unassessed. The output
explicitly records `time_validation = FALSE` and `interval_order_validation = FALSE`.

Two-digit-year formats return `not_fully_assessable` with `century_unspecified`.
No century is inferred. Month/year and year-only formats now receive calendar
checks at their supplied precision. No day or month is added. Unknown pattern IDs
are not assessed; malformed API
arguments or unknown catalogue versions raise errors rather than date findings.

The core assessment identifies CAL-1.0, `calendar-dates-core-0.2`, the exact
lexical catalogue version and selected pattern definition. Future background
integration can reuse a verified catalogue per mapping through the internal
checker instead of rereading it for every source row.
