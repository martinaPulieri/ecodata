# Browsing validation results

Open **Results** and choose the saved run. The header shows its execution state, saved configuration revision, operator and counts of saved findings. Counts refer to findings, not unique rows. Calendar classifications are shown separately in **Calendar validity**.

Choose a check in the left navigator. Only check families requested in that run appear. **Date formats** and **Calendar validity** remain separate assessments. Historical runs without calendar validation explicitly say it was not assessed.

The primary view is one three-column table: **Error name**, **Value with error**, and **Explanation**. **All checks** combines saved findings with adverse calendar/date classifications; selecting a check shows its issues. Successful classifications remain in the full saved-record views. The combined view displays an equivalent calendar classification once instead of repeating its lexical date issue; unrelated lexical issues remain visible.

**Rows per page** and **Page** appear in the footer below the issue table, with record/page information on the left and compact controls on the right. Expanded saved-record and saved-calendar tables have their own footers below their tables. Pagination applies to the complete saved issue population, not just the first fetched page. Each value includes its source file, row or group and mapped field where available. Open **Rule & evidence**, then **Complete saved record**, for the complete original evidence, including original text, row locators, mappings, candidate formats, character positions, spatial evidence and other saved fields. QUDT issue rows retain their measurement examples, custom annotations and allowed QUDT definition links.

**All saved records & classifications** retains the original full table for the selected view, including successful records where that check saved them. Its pagination is independent of the issue table. Calendar policy and original calendar classifications remain available by selecting **Calendar validity** and expanding this section. There is no severity or classification dropdown in the visible Results controls.

**Check summary & coverage** expands the selected check's classifications and summaries. **All findings** retains the saved finding-only view, including errors, critical findings, warnings and information across the saved run. **Check coverage** shows applicability, execution and evaluated populations. Completed execution and zero saved issues do not establish that a dataset passed scientific validation.

**All check summaries & coverage** preserves the complete run summary, including mapping-level coverage and limitations. **Source and configuration provenance** retains source hashes, configuration hashes, rule versions and reference context.

These are saved results: changing views does not execute checks, change source values or rewrite historical results.
