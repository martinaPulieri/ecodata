# Calendar Checks Step 3 Implementation Plan

**Goal:** Assess month/year and year-only calendar components after confirmed
format matching, retaining original strings and supplied precision under CAL-1.0.

**Architecture:** Extend the existing pure `check_date_calendar()` core. Reuse
year/month/day range definitions across full and partial dates. Parse only the
components supplied by the existing immutable formats: YYYY-MM, YYYY, named
month/year, named year. Return precision-specific valid classifications and
component-specific invalid reasons. Do not invent a day/month or assess partial
dates as complete dates. Advance the core engine to 0.2; retain the result shape.

**Tech stack:** Existing R package, testthat and roxygen2; no dependencies added.

User approved Step 2 and authorised Step 3 only. Use TDD and executing-plans;
inspect the current core/catalogues, preserve other uncommitted changes, and
stop before Shiny/persistence integration. No commit or push.

- [x] Add failing tests for matched valid/invalid partial dates, four-digit year
  boundaries, original zeros, absent components, gating and missingness.
- [x] Extend the core using shared component range checks; keep full-date,
  timestamp, interval and two-digit-year behaviour compatible.
- [x] Regenerate API help; verify calendar/date/contract tests and obtain a fresh
  read-only review of Step 3.
- [x] Install/test the package, document results and stop for approval.

Ruling: This step adds calendar verdicts to existing confirmed formats. It does
not expand lexical formats (for example to MM/YYYY), infer precision from blank
components in a selected full-date group, or enable Shiny execution. Those would
be separate changes beyond the approved Step 3 scope.
