# Column type consistency implementation

Approved policy: infer observed numeric/text representations using the saved decimal mark; exclude blank values, retain literal NA as text, and report any mixture without a majority threshold. Preserve all original input values. Expected schema types remain outside this change.

1. Add pure column profiles with counts, nonblank proportions and bounded examples from both groups, with original source row numbers.
2. Freeze policy 1.1, preserve policy 1.0, execute alongside character scans, use distinct column targets and column coverage. Retain profiles even when finding detail budget is exhausted. Limited inputs disclose partial assessment.
3. Render profiles and mixed warnings; keep character counts separate and historical runs explicitly unassessed for type consistency.
4. Verify focused cases, full suite, and final review. No commit/push requested.

Progress: implementation complete. Initial tests failed for absent profiles/findings;
focused tests now pass. Final full suite passed: 3,614 assertions, zero failures,
errors, warnings or skips. Installed-package smoke
verification covers saved findings, original hashes, leading zeros and parser
settings. Fresh read-only feature review found no actionable defects.

Ruling: retain the existing checkout and its uncommitted character-check changes;
this feature extends them and the user has not requested publication.

Ruling: each column finding uses a column target and one representative original
in the existing locator index. The full bounded evidence for both numeric and text
groups, including original values and row numbers, is stored in its profile. This
preserves the index's one-original-per-target contract without inventing cell rows.

Verification caught an irrelevant character-position marker on column findings;
the new display regression failed before the fix and passed afterward (47
column-type assertions). Full-suite execution was restarted after this final fix.
