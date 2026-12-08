# User-defined duplicate comparisons verification

Implemented in the existing app on the current feature checkout. No commit,
push or merge was performed. Earlier approved uncommitted changes are preserved.

## Behavior

The current Duplicate check editor accepts independent named comparisons using
one or multiple source columns or the entire row. It does not require scientific
fields, a profile, semantic roles, units or coordinates. Entire row includes IDs;
optional displayed IDs never exclude values. Only listed comparisons execute.
Results report exact selected-value matches rather than scientific identity or
automatic conflicts. Existing legacy results and programmatic paths remain.

Per-comparison blank policies: literal comparison with disclosure, or skip rows
containing any selected blank. All-blank selected tuples are separately missing
comparison data. Source text is never normalized, reshaped, changed or removed.

## Venezia acceptance

Current source: data_examples/dati-macrozoobenthos-venezia_2011.csv, 468 data rows,
236 columns. SHA-256 unchanged:
2a1863ca5361e6ee6aa2e568659c89ab9a578bbc49a752f342f566c58f2458d5.

| Comparison | Matching groups | Affected rows |
| --- | ---: | ---: |
| _id only | 0 | 0 |
| Abra alba only | 6 | 462 |
| COD STAZ + DATA PRELIEVO + REPLICA | 0 | 0 |
| Entire row, including _id | 0 | 0 |

Repeated Abra alba values do not establish whole-record duplication. The largest
group is 423 rows with recorded value zero; another group has 17 rows with one.
Rows with values occurring once do not enter a repeated group.

Acceptance operation: operation_7ca837975fb7e06cbcf26732cd54b73a in isolated
runtime ecodata-user-duplicates-final-20261208.

## Separate six-row fixture

The source was not edited. A separate illustrative CSV tests two copied-content
rows with different IDs (1/2), a different replica (3), a changed abundance (4),
and exact repeated rows (5/6).

- Repeated IDs: 1 group, rows 5/6.
- Station/date/replica: 2 groups, rows 1/2/4 and 5/6.
- All columns except ID: 2 groups, rows 1/2 and 5/6; replica row 3 remains distinct.
- Entire row: 1 group, rows 5/6. Rows 1/2 have different IDs and do not match here.
- Five unique rows match at least one check; overlapping memberships are not added.

Operation: operation_6bd0cb98b494ebe8894b95c5fdd3bf44.

## Browser verification

App at http://127.0.0.1:8801/, current existing workspace and registered file:

- Next remains navigation-only; selecting Duplicate check prepares its columns.
- No scientific profile or context field appears in the new editor.
- Add comparison repeatedly creates independent entries; Remove omits the entry.
- Search selects Abra alba alone or COD STAZ + DATA PRELIEVO + REPLICA.
- Select all previews 236 columns; Clear previews zero; inclusive range COD STAZ
  through REPLICA previews seven columns. No metadata is excluded automatically.
- Replica omission notice appears for the one-column abundance comparison.
- Entire-row check previews 236 columns and explicitly includes source IDs.
- Only three chosen comparisons were submitted, in the duplicates family alone.
- Run saved revision 5 and opened Results after completion.
- Results report entire-row 0 groups, Abra alba 6 groups/462 rows, and combined
  station/date/replica 0 groups; unique affected rows 462.
- Detail rows show comparison names, source positions, row numbers and original
  _id values. Large groups show bounded display notices; full evidence is saved.
- Browser operation: operation_97f80a19a6e41d5f8e0dee859498389f.

## Tests and review

- Initial core, worker and workspace tests failed before implementation.
- Final user-defined comparison suite: 65 assertions passed, zero failures,
  errors, warnings or skips.
- Earlier broad affected suite: 231 assertions passed before the final range,
  missing-data, replacement-scope and editor-shell assertions were added.
- Independent read-only review identified rapid bulk/Run ordering, noncurrent
  table draft loss, stale parser-bound selections and cleared displayed IDs.
  Each was reproduced by failing tests before fixes. Saved other-table settings
  outside the replacement scope are retained as well.
- Browser checking prompted isolation of the outer editor shell from its table
  picker; a failing shell-stability test was added before that correction.
- Legacy scientific UI tests explicitly inject the retained legacy editor;
  the workspace defaults to the new editor and has separate integration tests.
- Final installed-package build/check completed. The only warning is the existing
  non-ASCII portability warning in seven pre-existing files; no new check issue.
  The installed background worker passed selected-content matching, distinct
  replicas, saved IDs/original values and source-preservation checks.
- The complete source run passed 4,350 assertions and exposed two fixture errors:
  coordinate/time UI tests still expected the old default editor. Those fixtures
  now explicitly inject the retained scientific editor, like the other legacy
  tests. Both complete files were rerun: 118 assertions passed, zero failures,
  errors, warnings or skips. They had contributed 102 passes before the fixture
  errors, so combined regression coverage is 4,350 - 102 + 118 = 4,366 passing
  assertions. Only test fixtures changed after that full run; application code
  was unchanged. The final new-feature suite independently passed all 65 assertions.

## Publication verification

After reviewing the implementation, the user explicitly authorized commit, push
and merge to GitHub main. A fresh complete source run before publication passed
all 4,366 assertions, with zero failures, errors, warnings or skips. No application
code changed between that run and publication. Source datasets and temporary
acceptance artifacts are excluded from the commit.
