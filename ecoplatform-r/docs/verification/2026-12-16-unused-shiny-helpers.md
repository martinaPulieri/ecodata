# Approved unused Shiny helper cleanup — 16 December 2026

The user approved removing the six straightforward candidates from the review
of commit `5d12eff`. This removes eight unused internal functions:

- `report_provenance()`
- `cleaning_date_row_approved()`
- `workspace_empty()`
- `category_inventory_frame()`
- `unit_validation_summary()`
- `unit_vocabulary_label()`, `unit_vocabulary_summary_ui()` and
  `unit_vocabulary_term_ui()` (the entire unused `unit_vocabulary_panel.R` file)

Searches found no callers in application source, tests or tools. None is a
package export. The historical implementation plan mentioning
`unit_validation_summary()` is retained as a historical record.

The older `unit_information_ui()` / `unit_information_server()` module,
`unit_column_choices()` and `cleaning_date_value()` are preserved. No datasets,
saved configurations, validation results, audit records or SQL migrations are
changed.

## Reproduction

Use R 4.4.3 with the project's existing dependencies. On Windows, set
`LC_ALL` and `LANG` to `English_United States.utf8`, and set the R `LC_CTYPE`
locale to the same value. Set `ECODATA_QUARTO` to the existing Quarto executable
for the actual HTML, Word and PDF export checks. Add the existing dependency
libraries to `.libPaths()` and propagate them through `R_LIBS` / `R_LIBS_USER`
for worker processes.

From `ecoplatform-r/`, run:

```r
invisible(lapply(list.files("R", pattern = "[.]R$", full.names = TRUE), parse))
pkgload::load_all(".", quiet = TRUE)
stopifnot(is.function(unit_information_ui),
          is.function(unit_information_server),
          is.function(cleaning_date_value))
stopifnot(inherits(run_app(), "shiny.appobj"))
result <- testthat::test_dir(
  "tests/testthat",
  filter = "cleaning-report|cleaning-date|cleaning-timestamp|category|categories|unit|qudt|shiny-workspace|application-layout|results-navigator",
  reporter = "summary", stop_on_failure = FALSE)
colSums(as.data.frame(result)[, c("passed", "failed", "error", "warning", "skipped")])
```

Also run `git diff --check`, repeat the removed-name searches in source/tests/
tools, and confirm no diff for `mod_unit_information.R` or `cleaning_dates.R`.

## Results

- All 147 remaining R source files parsed successfully.
- `pkgload::load_all()` and construction of the Shiny application passed.
- The 31-file combined regression run recorded 999 passed assertions, three
  failed assertions and one error in one automatic-QUDT test, zero warnings,
  and one skipped optional Venezia dataset test (external file unavailable at
  the configured path).
- The affected QUDT file passed in isolation on both the untouched baseline
  and the cleaned code: 50 passed assertions each, no failures or warnings.
- The exact preceding application-layout / automatic-QUDT-Shiny / automatic-QUDT
  sequence passed on both the baseline and final cleaned code: 95 passed
  assertions each, no failures, errors, warnings or skips.
- Source-file line-ending normalization overlapped the combined run. The app
  fingerprints executable source bytes at submission, execution and commit, so
  an edit during validation can invalidate a request. This is a possible cause
  of the transient failed run, rather than a demonstrated cleanup regression.
  No source files were edited during the successful final sequence rerun.
- Report tests included actual HTML, Word and PDF generation and passed.
- Removed-name searches in source, tests and tools returned no references.
- The explicitly retained source files have no diff against the baseline.
- `git diff --check` passed.

The first run was interrupted after locale warnings under the unsupported
`C.UTF-8` Windows setting. The completed checks above used the supported UTF-8
locale described in Reproduction. The entire package test suite was not run.
