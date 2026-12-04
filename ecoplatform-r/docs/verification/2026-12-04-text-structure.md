# Text structure validation verification

Approved scope: optional structural scanning of headers/decoded cells; allow accents,
scientific symbols and ordinary punctuation; report evidence without modifying input.
Implementation plan: docs/superpowers/plans/2026-12-04-text-structure.md.

## Implementation

Added the versioned text-structure-1.0 catalogue, pure batched scanner, typed
header/cell finding contract and structure family. Reused full-table parsing,
frozen requests, background workers, cancellation, source-integrity checks,
atomic SQLite persistence and paginated findings. Existing JSON/family columns
support this addition; no migration or new dependency. Finding counts are separate
from unique affected headers/cells. The 100,000 default detail budget is shared
across tables; scanning/counting continues within reader quotas after it is reached.

Validation has one additional unchecked family. Structure-only submission skips
unselected date/geographic drafts. Results chooses the structural detail view when
the previously selected detail type does not belong to the run. Both dedicated and
general finding views bound long structural previews and escape markup; full
originals remain saved. Character positions are Unicode code points, not bytes.

## Tests and review

Observed missing-scanner tests failing before implementation. First scanner run
exposed Windows PCRE byte-mode compilation of a high Unicode escape in ASCII-only
display text. Replaced that display comparison with numeric code-point matching
and explicitly enabled UTF mode in the replacement-character rule. Added ASCII
regression. All 28 scanner assertions passed.

Observed structure-family submission rejected before integration. After worker,
snapshot and query support: 55 assertions passed. Additional safety/UI tests first
failed on the missing Shiny family option. Initial full structural set: 86 passed.

Fresh read-only review found one P2: general Findings bypassed the dedicated view's
long-original display bound. Regression reproduced two failures. The general view
now uses the same bounded preview, while testing the complete saved original.
Expanded structural set: **94 assertions passed**, zero failures, errors, warnings
or skips; exit 0. Covers allowed Unicode/punctuation, all seven rules, code-point
offsets after emoji, bounded evidence, header targets/duplicate names, scans beyond
preview, archive mixed families, global detail budget, quoted TSV newlines,
unreadable siblings, limited/headerless preparation, cancellation, source races,
catalogue integrity, persistence/reopen and escaped Shiny output.

Commands: Rscript --vanilla ../../check-text-structure.R from ecoplatform-r/ with
existing ECODATA_R_LIBRARY/R_LIBS_USER. Logs outside checkout:
tmp/text-structure-red.log, tmp/text-structure-scanner-final.log,
tmp/text-structure-execution-red.log, tmp/text-structure-execution-green.log,
tmp/text-structure-ui-red.log, tmp/text-structure-review-red.log,
tmp/text-structure-focused-final.log. R help regenerated for the extended family/
detail-kind arguments; roxygen modified only the two corresponding Rd files.

Full suite: **3,567 assertions passed**, zero failures, errors, warnings or skips;
Rscript --vanilla tools/test-step1.R exited 0. Log: tmp/text-structure-full.log.
Production R/rule files remained unchanged during that run.

Isolated R CMD INSTALL succeeded, followed by installed-package smoke covering the
rule resource, allowed Unicode text, structure-only worker, saved header/cell
findings and UI. Exit 0; logs tmp/text-structure-install-final.log and
tmp/text-structure-installed-smoke.log. First install attempt lacked the existing
RSQLite library on R CMD's search path; explicitly setting R_LIBS to the existing
development dependency library resolved it. No dependencies or global packages changed.

## Browser verification

Actual isolated app: localhost:8831, %TEMP%/ecodata-text-structure-review-20261204,
synthetic text-structure-demo.csv only. All families started unchecked. Used the
existing Save/preview, Next and Run button, selecting structure alone without date
or geographic fields. Queued progress appeared, then Results opened automatically
with Text structure findings selected. The unchanged revision was used for the run.

Observed the expected **5 assessed headers, 10 assessed cells, 1 affected header,
3 affected cells and 6 findings** (five warnings and one informational). Accented
scientific text and degree/unit symbols were unflagged. Header and cell locations,
[SPACE]/[TAB]/U+200B/U+FFFD markers and positions were correct. Information filter
reduced the view to the single embedded-tab finding. Browser warnings/errors empty;
R app log contained normal startup/listening only. No user-data validation submitted.

Main app reloaded at localhost:8797 with the existing runtime/reference settings;
no real-data validation was submitted. Isolated review app stopped after verification.
Final git diff --check passed (LF/CRLF normalization advisory only).
No staging, commit or push for this increment.
