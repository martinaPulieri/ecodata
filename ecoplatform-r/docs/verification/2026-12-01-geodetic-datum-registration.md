# Geodetic Datum registration verification — 1 December 2026

Scope: user-approved simplified geographic registration mockup, single Run,
datum suggestions, projected numeric checks, country/locality comparison against
compatible references and progress. No Darwin Core mapping or coordinate
conversion is implemented. No staging, commits, pushes or deployment.

## Automated and review evidence

Initial test-first failures reproduced missing catalogue/projected/locality
functions and the old evidence/save workflow. Focused geographic/date regression
then passed 502 assertions before the final review fixes (`tmp/datum-focused.log`).

One fresh review identified five consequential cases: historical/overlapping
country false passes; discarded edits on other archive tables; contradictory
datum suggestions; dropped pre-existing environment settings; and overly broad
reference invalidation. Reproducing regressions failed before the fixes
(`tmp/datum-review-red-all.log`). The first fix run passed 54 assertions, zero
failures/errors/warnings/skips (`tmp/datum-review-green.log`). Projected component
diagnostics were also corrected to retain X/Y names rather than latitude/longitude.

Additional coverage includes exact same-system locality inclusion, mismatch and
boundary uncertainty; duplicate names; incompatible datum; integrity change after
staging; a no-conversion sentinel; source hashes; persisted locality counts;
one revision for combined date/geographic selections; duplicate Run clicks; and
historical country outcomes independent of unrelated projected references.

The subsequent focused check passed 57 assertions, including compatible disputed
mask availability and WGS84 locality screening (`tmp/datum-final-focused.log`).
Browser acceptance additionally reproduced two outdated captions in ten-rule /
combined workflows (`tmp/datum-captions-red.log`); their text was corrected before
the final verification below. An earlier full regression was stopped to make
these final display corrections; it is not counted as a complete run.

## Browser and installed-package acceptance

`tools/manual-datum-interface.R` copied the supplied
`9dc22d78-c41c-43ac-ba09-647e5c75f0a8.csv` into a separate temporary review runtime.
Comma delimiter and decimal comma were set explicitly. The browser generated a
preview and prepared Missing information. It suggested Gauss–Boaga West from the
headers, showed Easting/X and Northing/Y, omitted the removed evidence/category
fields, checkbox and save button, and allowed Run with geography alone. Selecting
LAGUNA as locality and clicking Run registered revision 4 and started the actual
supervised worker with the live progress bar. No source was converted.

The saved result contained 42 original projected rows over two SQL pages, ten
independent rule counts and exact first-row strings `1761998,2` / `4996281,44`.
GEO-10 reported unavailable reference geometry in the declared datum, rather than
claiming a locality match. No country was fabricated for the file. The original
input path was never written by the test. The first review server was stopped
after inspection and caption corrections.

Isolated package installation passed, including loading from temporary and final
locations (`tmp/datum-install.log`). The installed-package synthetic worker test
passed original X/Y, ten rules, explicit missing locality reference, schema v3
and identical reopening retrieval (`tmp/datum-installed-smoke.log`). Final-code
checks following the caption corrections also passed: 59 focused assertions,
zero failures/errors/warnings/skips (`tmp/datum-captions-green.log`); repeated
isolated installation (`tmp/datum-install-final.log`); and the installed-package
worker/reopen acceptance (`tmp/datum-installed-final.log`).

The final interface was reloaded into a fresh review workspace at
`http://127.0.0.1:8792/`. Its revised captions, datum suggestion and live Running
progress bar were verified. The same browser flow saved the CSV's 42 projected
rows again. An installed-package query of that runtime independently checked
ten rule summaries, all 42 explicit GEO-10 reference limitations, exact original
first-row coordinate strings, four configuration revisions (including setup and
preview), exactly one scientific run and identical results after reopening.
The registered hash equals the original CSV hash (`tmp/datum-user-acceptance.log`).
The final review app remains available in its separate temporary runtime for
user inspection. Existing application workspaces were not overwritten.

The caption-corrected full suite passed 1,761 assertions, with zero failures,
errors, warnings or skips (`tmp/datum-full-release.log`). A final additional
regression then reproduced a dependency-key mismatch for per-record datum values
containing surrounding whitespace (`tmp/datum-key-red.log`). The dependency key
now uses the same whitespace handling as datum recognition, while preserving the
original datum text. Its direct regression passes (`tmp/datum-key-green.log`).
The final complete suite including that additional assertion passed **1,762**
assertions, with zero failures, errors, warnings or skips
(`tmp/datum-full-complete.log`). This includes all 1,702 earlier assertions and
60 assertions for the approved registration increment. Final installation
(`tmp/datum-install-complete.log`) and installed-package worker/reopen acceptance
(`tmp/datum-installed-complete.log`) also passed.

Final `git diff --check` passed and the Git index is empty. No staging, commit,
push, merge, external publication or subsequent implementation was performed.
The increment is complete and awaits user approval before further work.

## Limits

The default Natural Earth bundle contains neither projected reference products
nor locality boundaries. Those spatial checks report their missing prerequisites
until compatible reviewed layers are supplied. No boundaries or scientific
findings are invented for the user's dataset. Unique-coordinate throughput is
not newly benchmarked. Geographic comparisons preserve conservative border,
historical and territorial interpretation; no habitat inference is added.

Prior uncommitted geography work is preserved. Work stops for approval after this
increment; Harmonisation and calendar validation remain deferred.
