# Download validation and cleaning reports

Open **Clean**, select the saved dataset version, then choose **Download report**.
The single dropdown offers **PDF document (.pdf)**, **HTML report (.html)** and
**Word document (.docx)**. Formats contain the same saved evidence; Word is editable
and HTML is self-contained. Existing cleaned-dataset/change-log downloads remain.
Choose **View report in browser** to open the same report in a new browser tab
without downloading a file. The report uses the selected saved context at the
time it is opened. Preview responses are session-scoped and are not cached.

The report uses the selected configuration and matching selected Results run.
Where no matching run is selected, it uses the newest request for that exact
version/configuration. It never uses a parent's completed assessment as the
assessment of a cleaned child that is queued, failed, cancelled or not assessed.

The report includes errors and other findings with source tables, fields, affected
logical data rows, original evidence, explanations and the current saved state;
measurement-to-unit associations with original expressions, sources and row scopes;
cleaning types and every before/after cell change; and affected rows by source table.
Assessment before/after, coverage, follow-up and provenance remain available.
The downloads contain the main report only, with no appendices or raw evidence
blocks. Sibling cleaning branches are excluded. Readable tables include all saved
findings and changes, including values not on the visible Results page. Full
technical evidence remains in application history. The saved validation output
budget still bounds retained evidence;
coverage disclosures are not removed by exporting a report.

Issue counts follow the combined Results view (findings plus adverse date/calendar
classifications with equivalent lexical/calendar records reconciled). They are not
unique rows. Changed-cell counts and affected-row counts are separate. Evaluated
populations have check-specific units and must not be added across checks. Unknown
populations remain unknown. Changed methods/scope/populations are disclosed; a count
difference alone does not establish that cleaning resolved a scientific issue.

Downloading is read-only. It does not execute validation, apply corrections, retrieve
remote references or overwrite source files. Original/replacement values, actor and
rule/application evidence are included: share the resulting report accordingly.
Raw source values are escaped as text; report generation does not execute them.
Unit associations are resolved read-only from integrity-checked files using the
exact saved configuration, with the same reading limits as validation. Missing,
unknown, stale, unavailable and limited sources remain explicit. Different unit
expressions keep their own row scope; no fill-down, conversion, QUDT recheck or
scientific-suitability assessment occurs during export. Full association declarations
remain in application history. Baseline findings not returned
by revalidation are labelled as absent from that assessment, never automatically
declared resolved by cleaning.

## Local report dependencies

All formats require the **Quarto CLI**. Install from <https://quarto.org/docs/download/>
and place it on PATH, or set **ECODATA_QUARTO** to its executable. On this development
workspace a checksum-verified portable Quarto is also found at `tmp/report-tools/bin`.
It is a local dependency, not committed application data. No converter is downloaded
automatically by a report request.

PDF additionally requires Chrome/Chromium or Edge. Standard Windows locations are
detected; override with **ECODATA_REPORT_BROWSER**. PDF prints the same HTML, avoiding
a separate LaTeX installation. Browsers run headlessly with isolated temporary
profiles. Quarto does not execute source code. Per-download temporary files are
removed after success or failure; failed rendering produces no fake report.

Restart the Shiny application after updating source. Run the synthetic demonstration
from the package root with `Rscript --vanilla tools/manual-cleaning-report.R`.
It creates a fresh local runtime, performs whitespace, date/time and control-character cleaning with
revalidation, and produces all three actual reports under `evidence/cleaning-report/`.
Override output using ECODATA_REPORT_DEMO_OUTPUT and a fresh local runtime using
ECODATA_REPORT_DEMO_ROOT. Original research datasets are not used.
