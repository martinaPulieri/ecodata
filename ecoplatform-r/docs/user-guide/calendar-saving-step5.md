# Saved calendar validation results

New date validation runs save calendar results automatically. On Validation,
select Date formats and calendar validity under Checks to run, then select date
fields and formats from the dropdowns. The single Run validation action saves
the selections and runs both assessments in the same background process. Follow
progress or cancel the whole run on the Validation tab.

Under Results, select the run and review Saved calendar validity. Counts, filters
and paginated source rows remain available after reloading the browser, reopening
the repository or restarting the app. A completed run describes execution; it
does not mean all dates are valid. Saved coverage reports fields that were not
fully assessed because of missing declarations, disabled checks or row budgets.

Each saved calendar row includes the unmodified original values, field roles,
confirmed pattern, supplied precision, separate format and calendar results,
classification and explanation. For example, 30/02/2020 with confirmed DD/MM/YYYY
remains Matched for format, Invalid for calendar and Impossible date overall.
Month/year and year-only values retain their precision; no month or day is
invented. Two-digit years remain Not fully assessable without a century policy.
Timestamp and interval results cover calendar-date components only.

The saved run retains the exact source/configuration hashes, calendar policy,
rule snapshot and engine version. Source and configuration provenance shows their
identifiers and hashes. Changing current configuration or installed catalogues
does not reinterpret those results. Original files remain unchanged.

Calendar and format results commit together. Cancellation discards partial
classifications. A technical calendar assessment failure is recorded separately
and does not suppress independently completed format or other validation checks;
an insert failure rolls back the complete result transaction.

Historical runs created before calendar saving remain format-only. Their Results
panel says calendar validity was not assessed and asks for a new validation run.
Step 4's temporary session assessments are not backfilled into saved history.

This replaces the session-only limitation described in calendar-shiny-step4.md.
It adds no date conversion, Darwin Core mapping or Harmonisation work.
