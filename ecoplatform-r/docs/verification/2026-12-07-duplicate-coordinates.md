# Scientific duplicate coordinates: verification

Approved behavior: compare locality and available coordinates; missing latitude
or longitude falls back to locality with an explicitly less-precise finding.
Unknown selected datum retains latitude/longitude constraints and adds a distinct
uncertain-reference flag. All values remain exact text; no spatial conversion.

- Regression tests first failed because coordinate roles were not accepted;
  Shiny tests then failed for missing controls, approval invalidation and precision
  display. Engine/control implementation made the integrated 358 assertions pass.
- Independent review identified missing datum discarding known coordinate pairs.
  A five-assertion red regression reproduced this, then pair-first partitioning
  corrected it. Different known coordinate pairs/datums are never bridged by an
  unknown member. Partial latitude/longitude deliberately uses locality fallback.
- Review also found internal singleton buckets charging the output membership
  quota. A red boundary test reproduced rejection of a valid two-member group;
  the correction retains singleton context but charges only emitted candidates.
  Follow-up review reproduced the boundary success and found no significant issue.
- Final coordinate-specific suite: 72 passed, zero failures/errors/warnings/skips.
  Covers all profiles, locality plus coordinate agreement, exact spelling, zero,
  missing markers, partial pairs, missing locality, differing datums, unknown datum,
  cancellation, expansion limits, overlapping union counts, whole-group budgets,
  immutable confirmations, restart and Shiny submission/precision rendering.
  Log: tmp/duplicate-coordinates-final-targeted.log.
- Final package build and R CMD check --no-tests --no-manual completed; the same
  baseline non-ASCII portability warning remains in seven existing R files.
  Codepoint counts/content match HEAD for each warning file. Syntax, code, Rd,
  installation, namespace and code/documentation checks passed. Source tests run
  separately rather than duplicating the full suite inside R CMD check.
- Installed-package real background worker assessed four synthetic rows:
  coordinates group 1/2; locality-only fallback groups 1/2/3 and 3/4. The row with
  missing coordinates does not merge the two different known pairs. All four
  distinct affected rows and three precision flags survive persistence and SQL
  querying. Source integrity verified. Log: tmp/coordinate-package-final-smoke.log;
  check evidence: tmp/coordinate-package-final-evidence/.
- Refreshed idle app port 8799 with existing runtime/history preserved. In the
  browser selected locality, decimalLatitude, decimalLongitude and geodeticDatum
  in dedicated controls, confirmed and ran Duplicate check. The new Precision
  column shows all five scientific groups as Locality and coordinates with their
  original coordinate values. Exact/copy evidence still shows row numbers and IDs.
  Saved app run: operation_c19f45812ac365b2b5abef3bd9c9bfdd; source
  version_cbd0a27c2d1b18eb5b4927f408fcbde3; configuration revision 5.
  Read-only readback verifies 317 coordinate-ready rows, five coordinate groups,
  zero locality-only groups, two exact and three changed-ID groups, ten distinct
  affected rows and the unchanged original file hash. Local evidence:
  tmp/coordinate-app-verification.log. No source records were edited or removed.

Reproduce: tools/test-step1.R; test-scientific-duplicate-coordinates.R;
local helpers tmp/coordinate-package-smoke.R and tmp/coordinate-app-verification.R.

Final complete source suite: **4,113 passed**, zero failures, errors, warnings
or skips; tools/test-step1.R exited 0. Log:
tmp/duplicate-coordinates-full-final.log. The earlier full run was stopped before
completion to restart against the quota correction; only the final run is used
as completion evidence. Final git diff --check passed. Changes remain
uncommitted on the existing feature branch; no next feature, commit, push or
publication was performed.
