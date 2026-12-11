# Three categorical findings — verification, 10 December 2026

## Approved result

The approved mock replaces symmetric warnings on common spellings with comparison
values inside the affected finding. The new lifeStage run saves exactly three
findings: two warnings and one informational review suggestion.

| Data row | Flagged original | Comparison value | Observed comparison count |
| --- | --- | --- | --- |
| 6 | Copepodite stage  III | Copepodite stage III | 157 |
| 8 | copepodite stage V | Copepodite stage V | 364 |
| 20 | Juvenile stage | Juvenile | 316 |

The common spellings are no longer separate warnings. Their exact original values
remain in the inventory. Membership is unassessed with No dictionary; comparison
frequency is not a validity certificate, and similar-label suggestions require review.

## Verification

Final frozen-source tests: **271 passed, 0 failed, 0 errors, 0 warnings, 0 skipped**.
Filter: categorical, EcoPortal and shared results-error-table regressions. Log:
workspace tmp/category-three-findings-final.log. Snapshot:
tmp/ecodata-three-findings-final/ecoplatform-r. This is not an all-package test claim.

New tests reproduced five findings versus three before implementation, then verified
comparison values/counts, finding severity/totals, saved reopening, unchanged inventory,
ties, dominant references beyond the six-example index prefix, dictionary authority,
deselected checks, malformed whitespace majorities and empty columns. An earlier
consistency expectation counted both sides of a whitespace pair; it was updated to
the approved single-finding behaviour. Empty-column and blank-reference regressions
were reproduced before the guards were added.

Independent review found no actionable correctness, boundedness or rendering defect
in the focused implementation. All group positions participate in representative
selection; stored comparison examples remain bounded to five. Unique count maxima
are chosen among nonblank eligible spellings, excluding surrounding/repeated spaces
when whitespace checks are selected. Ties remain ambiguous; intrinsic whitespace
problems are retained. Exact dictionary membership remains authoritative.

## Actual dataset and live UI

tools/manual-category-consistency.R used an isolated temporary repository and the
supplied semicolon-delimited file. The actual background worker completed on all
2,082 rows / 19 lifeStage values. It asserted exactly three saved issues, two warnings
and one informational suggestion, and verified the source SHA-256 and repository
input integrity. Reopening retrieved identical saved inventory records.

CUA verified the real Shiny Results tab and selected Categorical columns view at
http://127.0.0.1:8915. The navigator and pagination both show three findings; the
table has Finding / Flagged value and comparison / Explanation columns. Rows 6,
8 and 20 show separate comparison sections and counts 157, 364 and 316. The
similar-label row is marked Review suggested. A full-page screenshot was inspected
and the results tab was kept open for the user.

Artifacts: workspace output/categorical-comparisons/lifeStage-results.html,
lifeStage-inventory.csv and demo-context.json. The demo loads the immutable final
snapshot. Prior active demos were preserved; only this task's port-8915 process
was restarted to load the final code.

Package build succeeded. R CMD check --no-tests --no-manual --no-vignettes finished
with no errors and one non-ASCII source warning. Logs and archive are saved in
output/categorical-comparisons; test assertions are reported separately above.
No original scientific values, existing run history, EcoPortal credentials or
unrelated shared changes were modified. No mixed commit, merge or push was made.
