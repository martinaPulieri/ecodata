# Partial separate dates verification

Scope: explicit month/year and year-only date structures in Shiny and the date
engine. Calendar validity and Harmonisation remain deferred. No commit or push.

## Evidence

- Regression tests first failed on the existing role restriction and absent
  Shiny structure choices (`tmp/partial-dates-red.log`, outside the checkout).
- New tests cover component missingness, exact role/pattern compatibility,
  four-digit year structure, original strings and leading zeros, retained old
  catalogue definitions, saved result reopening, source integrity, and both
  Shiny Run paths. New cases contribute 42 assertions.
- Isolated package installation completed successfully. The installed package
  loaded catalogue 1.3 and reopened all three browser-run records, checking year
  precision, original `2020` text, and the missing-year classification.
- Browser acceptance on `http://127.0.0.1:8793` used an isolated synthetic runtime
  under local AppData Temp. A saved month/year declaration reopened with just
  Month and Year selectors. Selecting Year only removed Month. Run remained
  disabled until a year column was selected. The background run completed with
  two recognised years, one missing year and zero incomplete rows. Saved details
  displayed Precision = year and original values.
- A separate read-only reviewer checked historical catalogue compatibility and
  role-aware matching without identifying a regression, but its final review
  was interrupted by a workspace credit limit. The remaining diff was inspected
  locally; this is not a completed independent review.

Full regression suite: **1,804 passed; zero failures, errors, warnings or skips**. Command: `Rscript --vanilla tools/test-step1.R` with the prepared dependency library. `git diff --check` also passed.
