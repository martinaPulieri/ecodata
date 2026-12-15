# Browsing validation results

Open **Results** and choose the saved run. The header shows its execution state, saved configuration revision, operator and counts of saved findings. Counts refer to findings, not unique rows. **All findings** is the first and default view.

Choose a check in the left navigator. Only check families requested in that run appear. **Dates format and validity** combines format and calendar issues in one view while preserving the distinct assessments. Historical runs without calendar validation explicitly say it was not assessed.

The primary view is one three-column table: **Error name**, **Value with error**, and **Explanation**. **All findings** shows persisted findings; selecting an individual check shows its issues. Successful classifications remain in the full saved-record views. **Dates format and validity** displays an equivalent calendar classification once instead of repeating its lexical date issue; unrelated lexical issues remain visible. Each date issue identifies a format or calendar check.

**Rows per page** and **Page** appear in the footer below the issue table, with record/page information on the left and compact controls on the right. Expanded saved-record and saved-calendar tables have their own footers below their tables. Pagination applies to the complete saved issue population, not just the first fetched page. Each value includes its source file, row or group and mapped field where available. Open **Rule & evidence**, then **Complete saved record**, for the complete original evidence, including original text, row locators, mappings, candidate formats, character positions, spatial evidence and other saved fields. QUDT issue rows retain their measurement examples, custom annotations and allowed QUDT definition links.

**All saved records & classifications** includes successful records where the check saved them. In **Dates format and validity**, format recognition and calendar results appear side by side for each mapped date field and source row. Its pagination is independent of the issue table. **Check summary & coverage** retains separate format and calendar counts, mapping coverage and the saved calendar policy. There is no severity or classification dropdown in the visible Results controls.

**Check summary & coverage** expands the selected check's classifications and summaries. **All findings** retains the saved finding-only view, including errors, critical findings, warnings and information across the saved run. Applicability, execution and evaluated populations remain in the expandable summaries; there is no separate Check coverage navigation view. Completed execution and zero saved issues do not establish that a dataset passed scientific validation.

**All check summaries & coverage** preserves the complete run summary, including mapping-level coverage and limitations. **Source and configuration provenance** retains source hashes, configuration hashes, rule versions and reference context.

These are saved results: changing views does not execute checks, change source values or rewrite historical results.
