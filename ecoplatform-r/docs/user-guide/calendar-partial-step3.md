# Calendar checks at month/year and year precision

Step 3 extends the standalone `check_date_calendar()` core to the existing
confirmed partial formats. It does not enable calendar assessment in Shiny or
saved runs; later integration awaits separate approval.

| Confirmed pattern | Original input | Calendar classification |
|---|---|---|
| YYYY-MM (`year-month`) | `2020-02` | Valid month/year |
| YYYY-MM (`year-month`) | `2020-13` | Impossible date: month out of range |
| YYYY (`year`) | `2020` | Valid year |
| YYYY (`year`) | `0000` | Impossible date: year out of range |
| Separate month/year (`split-month-year`) | month=`2`, year=`2020` | Valid month/year |
| Separate year (`split-year`) | year=`0001` | Valid year; zeros retained |

```r
check_date_calendar(list(value = "2020-02"), "year-month", confirmed = TRUE)
check_date_calendar(list(month = "02", year = "2020"), "split-month-year", TRUE)
check_date_calendar(list(value = "0001"), "year", confirmed = TRUE)
check_date_calendar(list(year = "2020"), "split-year", confirmed = TRUE)
```

Years must be 0001–9999 and supplied months must be 1–12. The output retains
separate format/calendar outcomes: `2020-13` is format matched and calendar
invalid. A year outside the selected four-digit format, such as `10000`, is
a format mismatch and receives no calendar verdict.

Valid classifications are `valid_month_year` or `valid_year`, with
`scope = partial_date` and `precision = month` or `year`. Temporary numeric
components contain only the supplied roles. `days_in_month` remains NULL: no
day is checked, selected or invented. February 1900 and February 2000 are both
valid month/year values, regardless of their different day counts.

Empty/whitespace-only values remain missing. A separate month/year row with one
blank component is incomplete; both blank is missing. A blank year-only row is
missing. A partially written single-field string such as `2020-` is a format
mismatch, rather than a separate-component incomplete result.

Selecting full day/month/year and leaving the day blank remains incomplete.
It does not silently become a month/year date. Missing required column bindings
remain a configuration prerequisite failure. Unconfirmed formats, mismatches and
incomplete rows do not reach calendar arithmetic. Two-digit-year formats still
require a separately approved century policy and remain not fully assessable.

Existing formats and immutable lexical catalogues remain unchanged. This step
does not add MM/YYYY or other new lexical formats. The core engine version is
`calendar-dates-core-0.2`; the plain assessment interface and CAL-1.0 policy
identifier are retained. Earlier Step 2 verification describes engine 0.1 at
that time and is not rewritten as though partial checks existed then.
