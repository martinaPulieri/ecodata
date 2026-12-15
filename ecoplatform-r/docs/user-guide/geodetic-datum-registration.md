# Geodetic Datum registration and one-action validation

This approved increment registers geographic or projected coordinates without
converting them. Darwin Core mapping, coordinate conversion and scientific
calendar validity remain later work.

## In Shiny

1. Register the source, review the reading settings and generate its preview.
   For quoted values such as `"1761998,2"`, the CSV delimiter may be comma while
   the declared decimal mark must also be comma. Both settings remain explicit.
2. Select Next. Under Missing information, review coordinate groups and choose
   Geodetic Datum. Geographic groups use latitude/longitude; projected groups
   use easting/X and northing/Y. Optional fields include country, country code,
   locality and horizontal uncertainty in metres.
3. Review any suggestion. Explicit recognized metadata takes precedence over
   headers. Conflicting or unresolved declarations remain unknown; coordinate
   magnitudes never establish a datum. Headers identifying Gauss–Boaga West may
   suggest EPSG:3003. Suggestions do not change the stored configuration until Run.
4. Choose any date fields/formats wanted in the same run. Select Run validation
   once. The displayed geographic registrations and date choices are recorded
   together in one append-only configuration revision and submitted to the
   supervised worker. No separate geographic save or confirmation checkbox is
   required. Provenance is recorded automatically from that operator action.
5. Follow the live progress bar and family/stage messages under Validation.
   The bar indicates activity where duration is unknown; it does not invent a
   percentage of records processed. Cancellation remains available. Results
   show original values, rule outcomes, references and limitations.

The form no longer asks for CRS evidence, field-confirmation evidence or marine/
terrestrial category text. Existing saved environment assignments and categories
remain preserved internally when the same group is edited. Older saved results
remain unchanged. Group drafts on visited archive tables are collected together;
other saved tables remain intact. Changing source/file/configuration retires the
prepared form and requires preparing the new context again.

The versioned dropdown contains WGS84 geographic EPSG:4326; Gauss–Boaga West/East
3003/3004; WGS84 UTM 32N/33N/34N 32632/32633/32634; ETRS89 UTM 32N/33N
25832/25833; ED50 UTM 32N/33N 23032/23033; IGM95 UTM 32N/33N 3064/3065.
Unknown and per-record declarations remain available.

## Scientific interpretation

Projected numbers receive pair, lexical/numeric and representation checks.
Latitude/longitude degree bounds are not applicable to projected axes. Supported
datum registration is not proof that the dataset selected the correct system.

GEO-10 assesses a supplied locality only against an exact, unambiguous geographic
reference in the same declared coordinate system. Close boundaries remain
uncertain. Names alone do not prove coordinate correctness. A missing, ambiguous,
invalid, changed or incompatible reference produces uncertainty or an explicit
not-evaluated outcome. Locality results do not infer marine/terrestrial habitat.

Projected country screening also requires a compatible disputed-area mask;
historical context and overlapping territories remain uncertain. A point outside
a land-country polygon requires territorial review rather than asserting an
offshore country mismatch. Existing WGS84 country and coastal checks retain
their approved conservative rules. No dataset coordinates are transformed.

## Optional compatible references

Italian administrative areas and Veneto lagoon references can now be prepared
as a pinned offline bundle in WGS84 and Gauss–Boaga West/East. The existing
Validation form includes locality type, exact parent-area scope, reference
readiness and an independent locality review margin. Results retain matched
feature identity and distance evidence. See [geographical locality checks](geographical-locality-checks.md)
for source licences, installation, limitations and the Configuration → Validation → Results workflow.

The default pinned Natural Earth bundle provides WGS84 screening; it does not
provide locality boundaries or projected layers. These are never downloaded or
manufactured during validation. Consequently projected/locality checks may be
limited until suitable reviewed reference data are provided.

For maintained local references, the selected non-synchronised reference folder
may contain `geographic-reference-manifest.json`, using the existing
`geographic-reference-manifest-1.0` contract. Its small contents are frozen at
submission. The original default manifest remains the fallback when absent.
All archive/member/derived hashes continue to be checked in the worker and
before atomic result storage.

An optional product role `places_<EPSG>` (for example `places_3003`) must contain
an sf polygon/multipolygon layer declaring that exact EPSG code, with nonmissing
`kind`, `name` and `code` columns. Kind is `locality` or `country`; empty code is
allowed where names are used. Projected reference units must be metres. Repeated
matching names/codes remain ambiguous. A `disputed_<EPSG>` sf/sfc layer declares
the corresponding disputed-area mask; a verified empty mask is explicit.
Reference preparation must document scope, release, licence and limitations.
This contract does not authorise creating new projected layers by conversion in
the validation workflow. A failed layer invalidates only dependent checks in its
coordinate system, retaining independent numeric and other reference outcomes.

See the [verification record](../verification/2026-12-01-geodetic-datum-registration.md).
