# Calendar Checks Step 2 Implementation Plan

**Goal:** Add a pure calendar checker gated by confirmed, successful format
matching, following approved CAL-1.0, without enabling later workflow steps.

**Architecture:** Add `check_date_calendar()` beside the existing pure coordinate
checker. Reuse immutable lexical pattern definitions; keep format and calendar
outcomes separate. Validate Gregorian full-date components with integer arithmetic,
never Date/POSIXct coercion, correction, inferred order or century expansion.
Full split groups and timestamp/interval date components use the same checker.
Partial formats are recognised but their calendar assessment explicitly waits
for Step 3. Existing lexical runners, Shiny and saved-result contracts stay as-is.

**Tech stack:** Existing R package, testthat, roxygen2; no new dependencies.

Use executing-plans, TDD and verification-before-completion. Continue in the
existing checkout and preserve earlier uncommitted changes. User authorises
Step 2 only: do not commit/push or proceed further without approval.

- [x] Add failing examples and boundary/gating tests for missing, incomplete,
  mismatched, unconfirmed, impossible and valid full dates, leap centuries,
  unsupported bindings, two-digit guards, timestamps and interval endpoints.
- [x] Implement the pure checker in `R/validation_calendar.R`, export/document
  its explicit confirmation interface, original values and scoped results.
- [x] Verify focused tests and compatibility; request a fresh read-only review.
- [x] Install/test the package, run appropriate regressions, document evidence
  and stop at the approval boundary.

Ruling: A standalone pure API makes Step 2 reviewable without prematurely changing
Shiny execution or persisted historical contracts (Steps 4/5). Partial-pattern
matching is a gate only; valid/invalid month/year and year-only assessments remain
deferred to Step 3 as the approved proposal specifies.
