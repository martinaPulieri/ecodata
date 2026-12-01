# Coordinate checks (Task 3, Step 3)

The coordinate engine evaluates the groups confirmed in Step 2. It is available
through R and, since Step 5, through
[Shiny execution and saved results](geography-shiny-results.md).

## Checks provided

- GEO-01: explicit CRS readiness. This increment recognises the pinned WGS 84
  aliases, including EPSG:4326, WGS84 and WGS 84. Unknown, missing and unsupported
  declarations remain explicit. No CRS is inferred or transformed.
- GEO-02: complete pair, incomplete pair (warning), or both missing (information).
- GEO-03: numeric syntax and finiteness. Numeric/pair checks work without a CRS.
  Invalid/nonfinite values produce critical findings; supported numeric syntax
  includes signs, integers, decimals and e/E exponents. DMS, hemisphere suffixes
  and units produce unsupported-format warnings. No conversion is attempted.
- GEO-04: inclusive latitude [-90,90] and longitude [-180,180] when the declared
  CRS is supported and both components are usable. No longitude wrapping or
  latitude/longitude swapping. Findings do not prevent independent rows/groups.
- GEO-09: information on outer whitespace in nonempty values. The parsed view
  may remove it, while the original string is always retained.

Zero remains a valid coordinate. Empty/Unicode-whitespace-only strings are
missing. Literal NA/NULL/NaN/Inf are not inferred missing markers. Exact
coordinate-specific markers such as -999 may be supplied as `missing_markers`
in an explicitly confirmed geographic declaration; numeric-zero markers are
rejected. Markers are matched before trimming and separately for each role.
The current form does not add a missing-marker editor.

Numeric parsing uses the table's saved decimal mark. A comma is never guessed
to be a decimal separator; thousands separators are unsupported. Numeric values
are temporary binary floating-point views. Exact decimal comparison at the
90/180 limits prevents rounding a just-outside value into an in-range pass.

Per-record CRS declarations are assessed independently, without a table default
overriding blanks or conflicts. Other geographic/projected CRSs are unsupported
for range checking until their axis/unit metadata can be resolved explicitly.
This does not mean their source coordinates are invalid.

## R interfaces

```r
check_coordinate_pair("95.2", "12.5", crs = "EPSG:4326")
check_coordinate_pair("41,9", "12,5", crs = "WGS84", decimal_mark = ",")
run_coordinate_validation(repo, version_id, config_id)
```

`check_coordinate_pair()` is pure and returns original strings, parsed component
details, CRS evidence and five rule assessments. `run_coordinate_validation()`
reads the exact source/configuration and returns independent group records and
coverage; it creates no configuration, operation, saved result or review record.

Results retain source/configuration hashes, mapping and actor evidence, rule
catalogue snapshot/hash, row locators, original values, temporary components and
per-rule outcomes/severity. Summary counts reconcile separately for each rule
and group. A row can have findings under more than one rule; these counts must
not be added to obtain a total of unique affected rows.

The default output budget is 25,000 row/group records across groups. A group
that cannot fit is explicitly limited without partial records; later independent
groups may still fit the remaining budget. Unreadable/stale groups are not
evaluated. Cancelled work discards all partial output. Source-byte changes during
assessment invalidate that resource's results while readable siblings continue.
Unknown population sizes remain unknown rather than being reported as zero.

The separately approved Step 4 adds [geographic consistency](geographic-consistency.md),
including country/environment screening, uncertainty and pinned references.
Step 5 integrates these checks into Shiny and saved results. Calendar validity
remains deferred.

## Synthetic acceptance

From the package directory, with the existing R dependency libraries configured:

```powershell
& 'C:/Program Files/R/R-4.4.3/bin/Rscript.exe' --vanilla tools/manual-coordinate-checks.R
```

This uses a new synthetic temporary runtime, checks nine rows and independently
specified expected results, verifies rule totals/source preservation/no result
writes, then repeats the service call after reopening SQLite.
