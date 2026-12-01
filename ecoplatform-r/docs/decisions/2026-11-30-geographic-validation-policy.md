# Task 3, Step 1: Geographic validation rules and reference-evidence policy

Date: 30 November 2026. Policy identifier: GEO-1.0.

Status: Policy approved by the user on 30 November 2026. The user subsequently
approved Steps 2–5 and authorised Step 6 (complete geographic workflow verification),
with no commit or push and a stop for approval before proceeding further.
The defaults below are approved application policy, not measured scientific facts.
Subsequent implementation approvals do not change these scientific defaults.
Later implementation steps remain subject to separate approval.

## Purpose and scope

Define reproducible, non-destructive RF09 checks for numeric coordinate fields,
coordinate pairs, geographic ranges, country consistency and declared
marine/terrestrial context. General ecological tables and supported archives
use the same rules after their geographic roles are declared or confirmed.

The approved workflow remains Missing information -> Validation -> Results.
Existing linkage and lexical-date checks continue independently. Calendar
validity, interval ordering, temporal cross-field consistency and metadata
coverage remain deferred, as do automatic correction and habitat inference.

## 1. Input interpretation and prerequisites

- Preserve source bytes and decoded original values. Store any temporary
  numeric interpretation separately with the exact parser/configuration revision.
- A mapping binds a source version, resource/member, table, original header,
  column position and role. Multiple coordinate groups are independent. Never
  join fields from different groups or resources by position alone.
- Descriptor declarations may supply roles; generic headers or sampled values
  produce suggestions only. User confirmation and evidence must be recorded.
- Required roles for pair checks are latitude and longitude; future projected
  inputs must use explicit x/y roles. Optional roles are country, country code,
  environment category and horizontal coordinate uncertainty in metres.
- CRS evidence may be table-level or a mapped per-record declaration. A record's
  explicit conflicting declaration is not silently overridden by a table default.
  A datum name alone is insufficient where axes, units or projection remain
  unresolved. No CRS is inferred from plausible values or field names.
- Initial executable spatial scope is confirmed WGS 84 geographic coordinates
  in decimal degrees. Named latitude/longitude roles determine field assignment;
  geometry construction uses x=longitude, y=latitude explicitly. Other geographic
  CRSs may receive range checks when degrees and axis roles are confirmed, but
  spatial overlay awaits an approved transformation policy. Projected CRS
  support and automatic transformations are deferred.
- Unknown/unsupported CRS does not block missingness, pair or numeric checks.
  Geographic range and overlay checks require their own usable prerequisites.

### Missing values and numeric representation

The following are policy choices for this increment:

| Input case | Interpretation |
| --- | --- |
| Empty or Unicode-whitespace-only decoded field | Missing; retain the exact text. |
| Additional missing markers | Only exact markers recorded in the field's confirmed configuration. No global inference. |
| `NA`, `NULL`, `NaN`, `Inf`, `-999` without a configured marker | Ordinary source strings; numeric syntax/finiteness/range rules apply. Never coerce to missing. |
| `0`, `-0`, `0.0` | Valid numeric zero; do not treat as missing or automatically flag as an error. |
| Optional sign, integer/decimal, optional e/E exponent | Accepted finite numeric syntax after temporary outer-whitespace removal. Examples: `+41`, `-0.5`, `.5`, `1.`, `4.19e1`. |
| Decimal point/comma | Use the confirmed numeric decimal mark. No guessing from individual values; no grouping separators. |
| DMS, hemisphere suffixes, embedded units or mixed separators | Unsupported coordinate representation; no automatic conversion. |
| Numeric syntax that overflows to infinity | Invalid finite numeric value. |
| Outer whitespace on a nonempty field | Record an informational representation diagnostic; original value unchanged. |

Field-specific missingness matters: `NA` is also a valid country code for
Namibia and must remain a country value unless an explicit field policy says
otherwise. Additional country-code missing markers that collide with a reference
code must require an explicit warning/confirmation in future configuration UI.

## 2. Result and severity contract

Each selected source row and mapped group receives one outcome for each enabled
rule, including rules whose prerequisites are missing. Assessment outcomes are
`pass`, `finding`, `uncertain`, `not_evaluated`, `not_applicable`. Technical
execution state remains separate: queued/running/completed/failed/interrupted/
cancelled, reusing the application contracts. An execution failure is never a
scientific pass or a finding about the source data.

Reasons distinguish missing, incomplete, invalid format, unsupported format,
out of range, missing CRS, unsupported CRS, missing context and unavailable
reference evidence. Missing is not synonymous with invalid.

Severity applies only to findings: `critical`, `warning`, `information`, matching
the project vocabulary. No new global stage-eligibility gate is introduced.
A critical finding identifies an unusable value for a dependent check; it does
not prevent independent checks or imply that every row must be reviewed.

| Rule / RF09 | Assessment and default severity |
| --- | --- |
| GEO-01 Mapping and CRS readiness | `not_evaluated` with precise reason for each affected check; unavailable/unsupported mapping or CRS is a prerequisite limitation, not a fabricated data error. |
| GEO-02 Coordinate pair completeness | Both absent: informational missing-pair finding. One absent: warning incomplete-pair finding. Both supplied: pass. A profile may make coordinates mandatory only through an explicit versioned requirement. |
| GEO-03 Coordinate numeric form | Missing component: not evaluated for that component. Non-numeric/nonfinite: critical finding. DMS/hemisphere form: warning unsupported-representation finding. Valid finite numeric form: pass. Component details coexist within one row/group/rule outcome. |
| GEO-04 Geographic coordinate ranges | Inclusive latitude [-90,90], longitude [-180,180]. Any applicable component outside range: critical finding. Otherwise pass. Missing components, invalid values or unsupported CRS produce not evaluated for the dependent pair-level assessment. No longitude wrapping or coordinate swapping. |
| GEO-05 Country-name/code resolution | Resolve supplied values against the frozen lookup and explicit aliases. A known name and known code identifying different units: warning. Unresolved/ambiguous values: uncertain with candidates/reason, not a claim that the country does not exist. Both absent: not applicable. A supplied code is not considered globally ISO-valid merely because it occurs in the spatial layer. |
| GEO-06 Coordinate/country consistency | With usable point and resolved country, report compatible screening, uncertain border/reference interpretation, or warning potential mismatch. No assignment of country from coordinates into source data. Offshore records without an explicit territorial expectation: not applicable for this check; do not treat a land-country polygon as an EEZ. |
| GEO-07 Declared environment consistency | With usable point and explicitly mapped marine/terrestrial expectation, report compatible screening, uncertain or warning potential mismatch. Unknown/freshwater/brackish/mixed context is not evaluated under the binary rule. Do not derive environment from species names or unrestricted habitat prose. |
| GEO-08 Coordinate uncertainty | If supplied, require finite numeric metres >0 under this policy. Invalid/nonpositive uncertainty: warning; skip dependent spatial assessments rather than substituting zero. Missing: record unknown uncertainty; point-based screening may proceed with that limitation. |
| GEO-09 Representation diagnostics | Nonempty outer whitespace: information; comparison/parse view and original text both recorded. |

Multiple diagnostics may attach to one rule outcome. For example, both
coordinates may be nonnumeric without counting that row twice in GEO-03 totals.
Absent rules remain absent from the requested population; requested rules with
missing prerequisites must appear as not evaluated. Summary totals reconcile
per source/table/group/rule, not by adding overlapping rule findings into a
single record count. Overall unique affected-row totals use distinct row keys.

## 3. Selected reference products and acquisition contract

Product selection is for coarse global screening. Versions below are those
listed by the publisher when inspected on 30 November 2026. They are not yet
downloaded, installed, hashed or verified against their archive contents.

| Purpose | Selected product / expected version | Constraint |
| --- | --- | --- |
| Country geometry and geographic names/codes | Natural Earth 1:10 million Admin 0 Map Units, 5.1.1 | Prefer map units to a sovereignty layer for territorial distinctions. Use explicit vetted unit-to-code crosswalk; unknown, sentinel and one-to-many code mappings remain unresolved. |
| Land/coast screening | Natural Earth 1:10 million Land, 5.1.1 | Cartographic screening; small islands and local coastline detail may be absent. |
| Inland-water ambiguity mask | Natural Earth 1:10 million Lakes + Reservoirs, 5.0.0 | Base present-day layer only. Avoid treating known lake interiors as sea or terrestrial habitat. Omitted water bodies remain a stated limitation. |

Natural Earth publishes these data as public domain. Its boundary viewpoint is
de facto; record that viewpoint explicitly. The selected map-unit release must
also supply a reviewed ambiguity mask/crosswalk for disputed or overlapping
territories. If the attributes cannot identify those cases reliably, acquire a
compatible disputed-area theme with its own manifest before enabling GEO-06;
do not silently assess disputed cases as ordinary mismatches.

The code/name lookup is a versioned derivative of vetted map-unit attributes and
explicit aliases, with per-entry source evidence. It is not an exhaustive ISO
registry or a global political authority. No fuzzy country matching, automatic
translation, sovereignty substitution or historical-country conversion.

Before reference-backed checks can run, each manifest must contain:

- Internal reference ID, publisher, product/layer, advertised and observed
  release, scale, viewpoint, spatial and temporal coverage, source/download URLs.
- Retrieval timestamp, licence evidence URL, archive and member SHA-256 hashes,
  byte sizes, required member names, feature count, CRS and required attributes.
- Import/tool versions, validation results and hashes for the exact derived
  geometry/index/crosswalk used. Any repair or conversion creates a derived
  reference with a transformation log; it never silently replaces a failed input.
- Known limitations, country/territory exceptions, topology/geometry checks and
  antimeridian/pole handling checks. No reference labelled simply "latest".

Store large reference files in managed local reference storage outside Dropbox;
store the manifests and small authored crosswalks as project resources. Reruns
use the exact frozen local references without network calls. Changed/missing
hashes or unusable geometry disable the dependent check with evidence; previous
run references remain identifiable. Acquisition and manifest verification belong
to a later authorised implementation step, not this policy-definition step.

## 4. Uncertainty and interpretation

Proposed default screening margins are 5,000 metres for country boundaries and
5,000 metres for coastlines/lake boundaries. These are author-selected,
configurable policy margins for coarse screening, not measured positional
accuracy or guaranteed error bounds of the reference products. The publisher's
1:10 million scale must not be interpreted as a resolution of ten metres.

Use geodesic metre distances and uncertainty regions, including at the
antimeridian and poles. With valid declared horizontal uncertainty u metres,
use a conservative review margin t+u, where t is the applicable policy margin.
Without u, use t with an explicit `coordinate_uncertainty_unknown` limitation;
never record an invented zero-metre uncertainty. Decimal precision alone does
not supply u. Invalid supplied u prevents GEO-06/GEO-07 evaluation.

Country screening compares the point/uncertainty region with the resolved unit:
interior compatible cases pass screening; boundary proximity, overlap or
multiple plausible units are uncertain; clear separation beyond the review
margin generates a warning. Disputed/historical/unsupported territory context
remains uncertain/not evaluated rather than a critical mismatch. Current
boundaries do not establish the territorial status of historical observations.

Environment screening first checks proximity to coast and lake boundaries:
within the margin is uncertain. Known lake interiors remain uncertain for the
binary marine/terrestrial rule. Outside those masks, compare the reference's
land/non-land screening result to the confirmed expectation. A mismatch is a
warning for review, not proof of incorrect habitat. Small islands, rivers,
wetlands, tides, estuaries and omitted lakes prevent this product from proving
marine/terrestrial ecological truth. A compatible result means only that no
contradiction was detected using this reference and policy.

## 5. Required result evidence

Each outcome records source/configuration IDs and hashes, resource/member,
table/group/row locator, mapped columns/roles, original values, temporary parsed
components, check ID/version, prerequisite/evaluation reason, severity when
applicable, CRS declaration and provenance, rule-policy hash, reference IDs and
hashes, crosswalk/alias revision, uncertainty and margin used, candidate units,
distance/relationship evidence where applicable, and execution/coverage state.
Review decisions stay separate from findings and do not turn failed checks
into passes. Threshold or mapping edits create a new configuration and run.

## 6. Acceptance examples for later implementation

These are specified expectations, not executed tests or observed source results.

| Synthetic input or condition | Expected behaviour |
| --- | --- |
| Latitude 95.2, longitude 12.5, confirmed WGS 84 | Numeric form passes; latitude range critical; overlays not evaluated. |
| Latitude 41.9, empty longitude | Incomplete-pair warning; overlay not evaluated. |
| Both coordinates empty | Missing-pair information; numeric/range/overlay not evaluated. |
| Latitude 0, longitude 0 | Numeric/pair/range checks pass; no zero-as-missing rule. |
| Latitude +90 or -90, longitude +180 or -180 | Inclusive bounds pass; spatial fixtures test both dateline representations and poles. |
| `41,9` under decimal-comma configuration | Parses as 41.9 in a temporary view; raw string preserved. |
| `41,9` under decimal-point configuration | Invalid numeric format, not guessed. |
| `NaN`, `Inf`, `1e999`, `41N` | First three fail finite numeric validation; last is unsupported representation. |
| Literal numeric field `NA`; countryCode `NA` | Coordinate invalid unless configured missing; country code resolves to Namibia if supported by the frozen crosswalk. |
| Valid numbers, CRS absent | Numeric/pair checks run; geographic ranges/overlays not evaluated. |
| Confirmed projected CRS | Numeric/pair checks run; degree ranges/overlays not evaluated in this increment. |
| WGS 84 table default, conflicting row datum | Affected row's CRS-dependent checks not evaluated pending clarification. |
| Synthetic known name/code refer to different units | Country consistency warning; do not silently pick one for overlay. |
| Point exactly at configured border/coast margin | Uncertain; inclusive margin comparison. |
| Declared u=100 m and t=5000 m, distance 5050 m | Uncertain because distance <=5100 m. |
| Supplied uncertainty 0, negative or nonnumeric | Uncertainty warning; dependent spatial checks not evaluated. |
| Uncertainty absent | Point screening allowed with unknown-uncertainty limitation. |
| Known lake interior with marine/terrestrial expectation | Binary environment result uncertain, not automatically ocean/land. |
| Offshore record with country but no territorial expectation | Country polygon check not applicable; independent environment check may run. |
| Reference missing, altered or unsupported territory code | Dependent check not evaluated or unresolved; independent rules continue. |
| Multiple rows/groups/resources; rerun after threshold edit | Coverage reconciles per rule/group; distinct context and immutable original values. |

Later verification must also test country/lake/coast topology, omitted-feature
limitations, configured missing-marker collisions, source isolation,
configuration invalidation, cancellation/restart, source hashes and saved-run
retrieval. No acceptance claim is made for any of those checks in Step 1.

## 7. Step 1 review and next gate

Step 1 delivered this policy only. The user approved the following decisions
before Step 2: initial WGS 84 spatial scope, numeric syntax and missingness policy,
severity assignments, selected reference products, limited country lookup,
5 km screening margins, unknown/invalid uncertainty handling and the conservative
marine/terrestrial interpretation. Steps 2–6 were subsequently authorised;
later steps still require approval.

## Sources inspected

- [Darwin Core terms](https://dwc.tdwg.org/terms/): coordinate roles, inclusive
  geographic bounds, datum evidence and positive horizontal-uncertainty meaning.
- [Natural Earth Admin 0 Details](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-details/): map-unit product and release.
- [Natural Earth Countries](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-countries/): territory distinctions and viewpoint caveats.
- [Natural Earth Land](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-land/): scale, release and coastal limitations.
- [Natural Earth Lakes](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-lakes/): base layer, release and coverage limitations.
- [Natural Earth terms of use](https://www.naturalearthdata.com/about/terms-of-use/): public-domain status.
- [Natural Earth disputed boundaries policy](https://www.naturalearthdata.com/about/disputed-boundaries-policy/): default viewpoint and alternative interpretations.

Project basis: workspace `docs/superpowers/plans/2026-11-23-ecological-platform-validation-first.md`,
Task 3; existing immutable-source and independent-check contracts; the proposal
approved in this chat. This document adds geographic policy without changing
the earlier linkage/date specification or claiming RF09 is implemented.
