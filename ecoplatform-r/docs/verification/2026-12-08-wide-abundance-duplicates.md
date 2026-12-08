# Wide-format abundance duplicate verification

## Current user dataset

Input: data_examples/dati-macrozoobenthos-venezia_2011.csv. This is the relocated
file supplied during implementation, not the earlier missing filename/version.
It is UTF-8 comma-separated, with 468 rows, nine metadata columns (including
_id), and 227 taxon abundance columns.

Confirmed acceptance mapping: _id is administrative; COD STAZ and LAGUNA are
location; DATA PRELIEVO is date; REPLICA distinguishes replicas; UNITA' DI MISURA
distinguishes units; GAUSS BOAGA OVEST X/Y are projected coordinates. The constant
reference label records the source's Gauss Boaga Ovest label, without assigning
an inferred EPSG code or performing a conversion. All 227 taxa participate.

The completed acceptance and final browser runs both assessed all 468 rows:
zero exact repeated-row groups, zero copied-content groups, zero scientific
matching groups, zero conflicting groups and zero insufficient rows under these
selected fields. Dates were compared literally; date/calendar checks were not
selected and no date declarations were saved.

Final browser operation: operation_7f705c0136edefb7919e643f3d93cdad, saved revision 6.
Acceptance operation: operation_cfbe554c3723b984bf8e968e36866114.
Original source bytes and registered copies were verified unchanged after testing.

## Synthetic cases derived into a separate temporary file

No synthetic records were added to the user's file. The temporary seven-row
fixture has a separate recordID column (demo-1 to demo-7):

| Rows | Expected and observed result |
|---|---|
| 1, 2 | Same replica and complete profile: precise match, despite different IDs |
| 3 | Identical profile but replica III: distinct from replica II rows |
| 4 | Same sample identity, changed Abra alba: conflict with rows 1/2 |
| 5 | Aggregate replica and density unit: distinct |
| 6 | Missing Y: explicitly less-precise locality-only candidates |
| 7 | Missing selected abundance: insufficient information; not zero-filled |

Saved scientific findings: precise match 1/2; locality-only match 1/2/6; precise
conflict 1/2/4; locality-only conflict 1/2/4/6; insufficient row 7. These overlap:
there are four unique affected rows across matches/conflicts, not a sum of group
sizes. Rows 3 and 5 are absent from every matching/conflict group.

Synthetic operation: operation_2c11f69ba83bb7e81e261ed48cea5077. Browser inspection
confirmed row numbers, source IDs, replica/unit context and differing-taxon
evidence. The UI shows and preserves all 227 selected taxon columns.

## Automated and installed verification

- Scientific/wide targeted suite before final review correction: 280 assertions
  passed, zero failures/errors/warnings/skips.
- Final wide suite: 51 assertions passed, including absent-replica disclosure,
  coordinate fallback, unknown CRS, literal values, whole-group budgets, parser
  retirement, stale UI confirmation and late differing-taxon evidence.
- Installed package build/check and actual background workers passed. The
  existing non-ASCII portability warning remains in seven pre-existing R files.
- An actual installed wide worker matched only same-replica rows 1/2, retained
  row 3 as a separate replica, and assessed the changed-value conflict.
- Independent review identified missing-replica disclosure; a failing regression
  reproduced it before correction. Follow-up review found no significant issue.
- One intermediate browser run was correctly discarded because help text changed
  during execution. After restart, the final stable-code run completed.

Full suite: **4,236 assertions passed**, zero failures, errors, warnings or skips.
The final 51-assertion wide suite also verifies the last projected-coordinate
help-text correction. No commit, push or merge was performed for this feature.
