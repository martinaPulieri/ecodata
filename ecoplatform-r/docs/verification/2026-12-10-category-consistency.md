# Categorical consistency verification — 10 December 2026

## Behaviour

Run membership and consistency checks now exposes three selectable options:
Case differences, Surrounding or repeated internal whitespace, and Similar labels
(one added word; review). New forms select all three. Selections, including an
explicitly empty set, are saved at Run checks with the categorical column.
Unselected comparisons are skipped. Legacy declarations without options retain
case/whitespace defaults. EcoPortal credentials remain empty.

Membership classifications/counts are preserved separately from diagnostics,
candidate labels and diagnostic row counts. No dictionary never certifies valid
membership. Similarity suggestions remain information for review and cannot alter
values, infer synonyms or choose a preferred spelling. Counts may overlap; both
case/whitespace spellings are related evidence. Normalisation affects comparison
keys only. Numeric codes and adjacent Roman stages are not edit-distance matched.

## Automated verification

Frozen source at workspace tmp/ecodata-consistency-reviewed/ecoplatform-r:
**194 passed, 0 failed, 0 errors, 0 warnings, 0 skipped** through
tools/test-categories.R's categorical/EcoPortal filter. Full log:
workspace tmp/category-consistency-reviewed.log. No all-package test pass is claimed.

Tests cover the three reported changes, exact dictionary membership, code/stage
safeguards, independent diagnostic counts/labels, option persistence/deselection,
immutable saved output and source integrity, plus the prior categorical/EcoPortal
regressions. Public parameter documentation was regenerated with roxygen2.

Independent review identified quadratic candidate retrieval for large groups of
equivalent strings. Index buckets now retain at most six positions (five examples
plus self exclusion), with separate bounded existence evidence for case/whitespace.
This avoids hiding a case variant behind many whitespace variants. Deselected
comparisons do no normalisation work. A deterministic regression reproduced the
deselection defect before the fix; all boundedness/existence tests pass afterward.

## Supplied dataset and actual worker

tools/manual-category-consistency.R reads the supplied ERROR.txt as semicolon text
in an isolated temporary repository. The original source SHA-256 is unchanged.
Actual background validation completed on 2,082 rows / 19 exact lifeStage values.

| Data row | Saved diagnostic |
| --- | --- |
| 6 | Possible whitespace variant: Copepodite stage  III |
| 8 | Possible case variant: copepodite stage V |
| 20 | Similar label - review suggested: Juvenile stage, compared with Juvenile |

Two additional findings show the related original uppercase/spacing spellings as
context. This yields four warnings and one information finding, rather than five
confirmed errors. Membership remains unassessed for all 2,082 rows. Diagnostic row
counts are 158 for whitespace, 365 for case and 1 for similar-label review.
Reopening the repository retrieved identical saved inventory records.

Artifacts in workspace output/categorical-consistency: lifeStage-results.html,
lifeStage-inventory.csv and demo-context.json. The live isolated app uses port 8913;
port 8911 was occupied and its process was preserved.

## Live UI verification

CUA successfully opened the updated Shiny app. Verified the supplied file, semicolon
reading, lifeStage column, No dictionary mode, three checked consistency options,
and the explanation distinguishing diagnostics from membership. Clicking Run checks
saved configuration revision 4, queued and completed the actual worker, and opened
Results automatically. The visible table showed row 6 whitespace, row 8 case and
row 20 similar-label review, with comparison labels and original values retained.
Form and results screenshots were inspected; the results tab was kept open.

The checkout contains unrelated concurrent work. No mixed commit, merge or push
was made. Package build/check results are in output/categorical-consistency.
