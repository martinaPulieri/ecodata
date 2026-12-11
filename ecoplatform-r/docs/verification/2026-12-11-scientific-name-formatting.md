# Scientific name formatting verification — 2026-12-11

The feature adds confirmed source selection for names in cells or column headers, offline formatting checks, optional local spelling comparisons, versioned rule snapshots, and saved findings with exact original values and source locations. No global taxonomic database is queried and validation never edits names.

Repository verification covered all 129 test contexts, including the 273-assertion taxonomy suite. Completed contexts were retained when two workers were interrupted to relieve memory pressure, and all interrupted contexts were resumed. The existing units-only background preparation test initially exceeded its 40-second deadline; its unchanged 26-assertion context passed on retry with reduced concurrency.

A fresh saved-results run on the supplied 2,082-row dataset found exactly the six altered acceptedNameUsage labels: Metridia longa sp., Polynoidae spp., Metridia subsp., Metridia longa cf. longa, Microcalanus SP.1 and Microcalanus SP.2. Eight findings were saved: four warnings and four information notices. The two Microcalanus labels each have a capitalization warning and an informal-identification notice; their distinct local identifiers are preserved.

All 76 cells containing Acartia (Acartiura) longiremis or Oikopleura (Vexillaria) vanhoeffeni remained unflagged. These recognised subgenus structures are explicitly not claimed to have undergone full component validation. The input file was unchanged.

Catalogue 1.1 extends marker recognition and incomplete-rank diagnostics and adds an informational review finding for otherwise unexplained unsupported structures. Catalogue 1.0 remains installed for frozen historical results. R API help pages were parsed successfully, and the staged diff passed whitespace checks.
