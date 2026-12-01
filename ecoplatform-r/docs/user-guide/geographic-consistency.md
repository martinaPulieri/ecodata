# Geographic consistency (Task 3, Step 4)

This read-only R service assesses GEO-05/06/07/08 using the coordinate checks
from Step 3 and an explicit, verified reference bundle. Step 5 adds
[Shiny execution and saved results](geography-shiny-results.md).
Calendar validity remains deferred.

## Reference setup

The pinned manifest is
`inst/reference-manifests/geography-natural-earth-1.0.json`. It records Natural
Earth map units 5.1.1 (298 features), land 5.1.1 (11 features), lakes 5.0.0
(1,355 features) and disputed areas 5.1.1 (99 features), all at 1:10 million.
The references are public domain; their source/licence URLs, releases, archive
and member hashes, derived hashes and software versions are in the manifest.

Raw and derived files remain in managed local storage outside Dropbox. Acquisition
is an explicit maintenance action; assessments never download or update data:

```powershell
Rscript --vanilla tools/acquire-geographic-references.R <local-reference-root>
```

The acquisition tool preserves existing raw archives, checks the approved release
and writes a fresh derived directory. Create the local root directory before
running it. Invalid source geometry (one map-unit and
19 lake features in these archives) is repaired only as a logged reference
derivation; raw files remain unchanged. A newly acquired bundle has a new manifest
snapshot and must be reviewed before replacing a pinned reference in deployment.

Loading verifies archives, extracted members, derived layers and the separate
lookup file. A changed/missing layer disables its dependent checks. A verified
country-name/code lookup can still run when country geometry is unavailable.
Only a small manifest and authored code are kept in the source project.

## Running checks

```r
reference <- load_geographic_reference(local_reference_root)
result <- run_geographic_consistency(repo, version_id, config_id,
                                    reference = reference)
```

The selected configuration must contain confirmed geographic groups. Missing
references remain explicit; independent checks continue. The service creates no
configuration, operation, saved scientific result or review decision.

- **GEO-05:** resolve supplied country names/codes against an explicit lookup.
  Conflicting known fields produce a warning. Unknown/ambiguous entries remain
  uncertain; literal `NA` remains Namibia's code where the lookup supports it.
  Lookup keys use outer-whitespace removal and ASCII case folding only; original
  text is retained. There is no fuzzy matching or sovereignty substitution.
- **GEO-06:** compare usable coordinates with a resolved country unit. Border
  proximity, overlapping polygons and disputed regions remain uncertain. Clear
  separation produces a potential-mismatch warning. Offshore points require an
  explicit territorial expectation; the layer is not an EEZ. Historical context
  remains uncertain, and unspecified temporal context is a recorded limitation.
- **GEO-07:** compare the location with an explicitly mapped marine/terrestrial
  category. Coasts, known lake interiors and lake boundaries remain uncertain.
  Unmapped freshwater/brackish/mixed prose is not guessed. Compatible screening
  means no contradiction detected in this reference, not proof of habitat.
- **GEO-08:** supplied horizontal uncertainty must be a finite positive number
  of metres. Invalid/nonpositive uncertainty produces a warning and blocks
  dependent spatial checks. Missing uncertainty remains unknown, never zero.

Country/coast margins default to 5,000 metres, increased by valid declared
uncertainty. They are policy screening margins, not reference accuracy bounds.
Distances and intersections use S2 spherical geodesic operations in metres,
including the dateline and poles; source coordinates are never transformed.

Optional confirmed-declaration settings are `spatial_margins` with `country_m`
and `coast_m`, `country_context` (`unspecified`, `current`, `historical`) and
`territorial_expectation` (explicit logical). Change these through a new confirmed
configuration revision. Step 5 also exposes these settings in the Shiny
geographic confirmation form and preserves them when other fields are edited.

Every row retains the original coordinate strings, parsed components, CRS
declaration/readiness, original country/environment/uncertainty strings, row/group
locator, evidence and margins. Frozen context retains source/configuration,
mapping/rule/reference hashes, software evidence, reference availability and load
limitations. Per-rule counts reconcile independently; overlapping findings are
not added into a unique-row total. Cancellation discards partial results, and
post-evaluation integrity checks invalidate affected source/reference results.

## Interpretation and operational limits

The country lookup is reference-scoped and does not establish exhaustive ISO,
political or historical validity. Small islands, lakes, estuaries and tides are
not comprehensively represented. Inspection also found a roughly kilometre-wide
land polygon enclosing `(0,0)` in the pinned land layer. It is preserved and
recorded as a reference limitation; zero coordinates remain valid numeric values.
This explains why zero coordinates must not be used as an assumed-ocean fixture.

Reference preparation and unique-coordinate queries have a nontrivial cost.
A review probe of 20 scalar observations took 1.47 seconds after preparation;
this is an observation, not a capacity guarantee. The default 25,000-row/group
quota is an output-memory bound, not an interactive-time target. Repeated exact
scientific inputs reuse assessments within a frozen call while every row keeps
its own evidence. Large populations of unique coordinates still require workload
benchmarking and potentially batched queries before large production workloads.

## Reproducible acceptance

```powershell
Rscript --vanilla tools/manual-geographic-consistency.R <local-reference-root>
```

This creates a fresh synthetic runtime and verifies seven independently specified
cases against the real pinned reference: compatible land/country, environment
mismatch, offshore marine context, lake uncertainty, invalid uncertainty, the
dateline and North Pole. It checks source/reference hashes, per-rule totals, no
result writes and identical output after reopening SQLite. No research data or
existing application runtime is used.
