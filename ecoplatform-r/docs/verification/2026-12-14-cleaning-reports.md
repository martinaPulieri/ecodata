# Clean Download report verification

## Approved scope

One Download report dropdown in Clean, offering PDF, HTML and Word (.docx).
One saved-evidence model supplies the six approved report sections plus complete
saved change/issue appendices, coverage and reproducibility identities. No extra
Report tab or data correction was introduced. Existing downloads remain.

## Reporting tests

Command: R 4.4.3, `tmp/run-cleaning-report-tests.R`, filter `^cleaning-report`,
Windows UTF-8 locale. Final focused result: **69 assertions passed; zero failures,
errors, warnings or skips**. Includes actual file conversion/signature/content
checks for PDF, HTML and DOCX; pending/cancelled requests; exact configuration/run
binding; sibling exclusion; two cleaning rounds; distinct-row counting; 205 saved
issues across pagination; hostile markup and Unicode; converter failure handling;
and the three namespaced download actions.

Independent review identified resource-key normalization and family-level failure
disclosure. Both were reproduced as failing tests and fixed. Family failures are
retained even when they have no mapping records. Compared resource identities are
normalized by ordinal; actual version numbers remain correct across branches.

## Real application check

The actual Shiny application was started with a separate synthetic local runtime.
Selected version 3 in Cleaning displayed Download report with PDF document (.pdf),
HTML report (.html) and Word document (.docx). Clicking HTML generated and downloaded
a real self-contained report through the Shiny download handler. The dropdown
remained usable afterward. Screenshot: workspace `output/cleaning-report/clean-download-report.jpg`.

## Generated files and layout

`tools/manual-cleaning-report.R` creates four synthetic occurrence rows, performs
two whitespace corrections and two date/time standardisations across two distinct
rows, and revalidates each derived version. Saved issue totals were 9 before and
3 after; altered date declarations are disclosed, so no unsupported causal
improvement claim is made. Original values remain in the audit.

All three actual reports are under workspace `output/cleaning-report/`.
The final PDF is 8 A4 pages including complete appendices. The styled Word output
was rendered by a verified separate native Word process to 7 pages. Every page
was inspected. Long JSON audit records wrap in both print formats; Word's source
style explicitly permits character-level line breaking. Source strings are
preserved losslessly by JSON escaping rather than modified for display.

Quarto 1.11.9 portable was obtained from its official release and checked against
SHA-256 `eda220a2f39c392f622049de013ddf7b4dfdf019ba877f251be14ce43e5734d1`.
It is a workspace-local dependency, not source-controlled application data.
PDF uses the installed Chrome headlessly with an isolated temporary profile.
Word does not require Microsoft Word for generation; native Word was used only
for layout verification.

## Concurrent checkout work

The active checkout already had substantial uncommitted changes. During testing,
another session continued changing application modules (including workspace,
Validation and configuration UI). Active-checkout broad test runs therefore
contained invalidated code snapshots and are not represented as a clean release.
Unrelated source edits were not reverted, staged or published. A frozen copy of
the reporting integration was prepared for the final broader check.

Final frozen integration result: **413 assertions passed; zero failures, errors,
warnings or skips**. Filter:
`^cleaning-(report|controls|service|shiny|delivery|results|display)|^results|^shiny-validation$|^unified-validation$`.
Log: workspace `tmp/cleaning-report-frozen-regression.log`.
SHA-256 comparisons confirmed that the Clean module, all four report R files,
report CSS and Word reference asset in the active checkout match those verified
in the frozen copy. Local feature files remain in the active checkout; no
combined dirty-checkout commit or push was attempted.
