# Sample context and automatic content comparison verification

Implemented within the existing Duplicate check, on top of the uncommitted wide
abundance and range-selection changes. New wide configurations default to sample
context plus all remaining content; existing manual configurations stay manual.
Confirmed administrative IDs alone are excluded. Different replicas, dates,
units and other confirmed sample distinctions remain separate.

## Current Venezia file

Source: `data_examples/dati-macrozoobenthos-venezia_2011.csv`, 468 rows,
236 columns. SHA-256 before and after verification:
`2a1863ca5361e6ee6aa2e568659c89ab9a578bbc49a752f342f566c58f2458d5`.

- Context: COD STAZ, LAGUNA, X, Y, DATA PRELIEVO, UNITA' DI MISURA, REPLICA
  (7 columns). Coordinates compare literally with the separately confirmed
  Gauss Boaga Ovest reference label; no conversion is performed.
- Confirmed administrative ID: _id (1 column).
- Automatically compared content: STAZIONE plus all 227 taxon columns
  (228 columns). The blank STAZIONE column is included and disclosed rather
  than silently excluded or treated as essential context.
- All 468 rows eligible; zero matching groups, conflicting groups or
  insufficient rows. Missing content does not imply missing values are known.
- Isolated acceptance operation: operation_60df0b1f3bbef644fcd9425474d01184.

## Separate nine-row acceptance fixture

The source file was not edited. A separate fixture derived from one source row
tested changed IDs, replicas, units, abundances, notes and missing values.

- Rows 1/2: matching recorded content with complete coordinates.
- Rows 1/2/6: locality-only candidate because row 6 lacks Y; precision disclosed.
- Rows 1/2/4/7/9: possible conflict, complete coordinates. Changed abundance
  (4), partially missing abundance (7), and changed STAZIONE text (9) are retained.
- Rows 1/2/4/6/7/9: corresponding locality-only conflict candidate.
- Row 8: insufficient because all remaining content is missing.
- Row 3 (different replica) and row 5 (aggregate/unit distinction): separate.
- Overlapping groups affect 6 unique rows; row 8 is separately insufficient.
- Operation: operation_671260464e1383dd616fa7f2e9c3b18e.

## Automated and installed checks

- Final automatic-content suite: 43 assertions passed, no failures, errors,
  warnings or skips. Includes empty tables, schema-derived partitions, ID/context
  overlap, no remaining content, cancellation, coordinate fallback without
  bridging incompatible coordinates, missing references, blank versus zero,
  frozen worker dispatch, legacy mode defaults and hidden range state.
- Broader affected suite before the final four edge assertions: 413 passed.
- Actual installed-package background worker passed: all remaining columns,
  including an unused blank column, compared; administrative IDs excluded;
  different replicas retained; incomplete-content evidence saved.
- Package build/check completed with the existing non-ASCII portability warning
  in seven pre-existing files. No new package-check issue was reported.
- Independent read-only review identified an empty-table edge case and a
  missing-reference marker edge case; both were reproduced with failing tests,
  corrected, and reviewed again with no remaining significant finding.
- Full source regression suite: 4,301 assertions passed, zero failures, errors,
  warnings or skips. This includes shared whole-group budget, cancellation,
  history, source-integrity, manual scientific and unified Duplicate check tests.

## Browser checks

The running app at http://127.0.0.1:8801/ retained the existing manual configuration
as Custom scientific fields. Switching to automatic mode hid taxon/range controls
and showed the server-derived 7 / 1 / 228 partition with expandable lists.
Station context was confirmed as COD STAZ; replica and unit mappings were retained.
The existing Duplicate check alone was submitted using saved revision 5.
Browser operation `operation_808575450b12e062739b4c77f55c970a` completed and
opened Results automatically. Both duplicate families completed: 468 rows
assessed, zero groups, zero insufficient rows, zero omitted findings. Coverage
explicitly reports 228 remaining content columns, separate replicas, and 468
rows with missing recorded content compared literally rather than filled with
zero. Only the two Duplicate check families were submitted.

No commit, push or merge has been performed.
