# Italian administrative areas and Veneto lagoon checks

## Existing workflow

1. In **Configuration**, select **Coordinates and geographic consistency**, then **Next**.
2. In **Validation**, confirm coordinate columns and Geodetic Datum. Gauss–Boaga West is EPSG:3003 and East is EPSG:3004. A header suggestion is not proof of the coordinate system.
3. Select the locality column and its **Locality type**: municipality, province/metropolitan city, region, or lagoon/waterbody. `LAGUNA=Venezia` needs the lagoon type; the municipality has a different boundary. Sampling-station references are not part of this release.
4. Optionally enter an exact **Parent area** name or code, e.g. `Veneto`, `05`, `VE`, or `027` for the relevant administrative level. Match ambiguity is never resolved using the point's location. Create a separate coordinate group to assess another locality field or administrative level.
5. Review **Reference readiness**. This reads the small manifest only; geometry and file hashes are checked by the worker. Per-record CRS coverage depends on each record's declaration.
6. Under **Context, review margins and missing markers**, review the independent locality boundary margin. Its default is 100 m, a provisional screening policy rather than certified accuracy. The effective margin adds known reference accuracy, recorded transformation accuracy and supplied positive coordinate uncertainty. Unknown components remain explicit limitations.
7. Expand **Geographic reference settings** and select the installed bundle folder if needed. Choose the existing **Run checks** action. Source coordinates are never converted or corrected.
8. In **Results**, select **Coordinates & geography**. Record evidence includes the matched locality, locality type, stable reference feature, reference release, boundary distance and effective margin, alongside original values and the existing rule outcomes. Expand all fields/evidence for the complete saved context.

## Interpretation

- **Pass / compatible screening:** inside the resolved feature beyond the review margin. This supports spatial coherence, not exact coordinate correctness.
- **Potential locality mismatch:** outside the resolved feature beyond the margin. Review the coordinates, field meaning and CRS.
- **Uncertain:** ambiguous/unresolved name, near-boundary point, or explicitly historical context.
- **Not evaluated:** incompatible, unavailable, invalid or changed reference, unsupported station reference, or missing coordinate prerequisites.
- **Not applicable:** no locality value supplied.

Unknown coordinate uncertainty and uncertified source accuracy are disclosed even when screening is compatible. Modern boundaries do not establish historical validity; choose historical context when applicable. Projection use beyond a nominal Gauss–Boaga zone is screening, not certified geodetic accuracy. The Veneto source itself uses West coordinates beyond the nominal zone meridian. Regional datum operation accuracy does not establish accuracy on remote minor islands.

## References and preparation

The current pinned source catalogue is `inst/reference-manifests/italy-veneto-sources-1.1.json`. The 1.0 catalogue and installed bundle are retained for existing saved runs.

- [ISTAT 1 January 2026 administrative boundaries](https://www.istat.it/notizia/confini-delle-unita-amministrative-a-fini-statistici-al-1-gennaio-2018-2/), generalised WGS84 UTM32N: municipalities, provinces/metropolitan cities, regions. Statistical boundaries, with no uniformly certified positional accuracy; later changes are not silently incorporated. [ISTAT CC BY 4.0 terms](https://www.istat.it/note-legali/).
- [ARPAV Specchi d'acqua metadata](https://geodati.gov.it/geoportale/visualizzazione-metadati/scheda-metadati?metadataid=arpa_ve:idrografia_specchio_acqua), native Monte Mario / Italy zone 1, metadata date 13 July 2022 and WFS snapshot 11 December 2026, CC BY 3.0. Used for lagoon surfaces other than the Venezia parent. CTR-derived water surfaces are not guaranteed to represent every ecological lagoon extent. Source features labelled `N.D.` are excluded. Independently identified equal names remain separate candidates.
- [ARPAV transitional waterbodies](https://geodati.gov.it/geoportale/visualizzazione-metadati/scheda-metadati?metadataid=arpa_ve%3Acorpi_idrici_transizione), 2017-2019 edition, metadata 15 April 2022, native EPSG:3003, WFS snapshot 11 December 2026, CC BY 3.0. The Venezia parent is the union of exactly CS, VLN, VLCS, EC, PNC2, ENC3, ENC4, ENC2, ENC1, PC3, PC1, PC4, PC2 and PNC1. Unknown or unrelated polygons are not added based on proximity or missing names.

### Suitability for the 2011 Venezia observations

Reviewed 14 December 2026: the [ARPAV waterbody map and list](https://www.arpa.veneto.it/temi-ambientali/acqua/acque-di-transizione/laguna-di-venezia/la-rete-di-monitoraggio/rete-stato-ambientale) attributes the fourteen-waterbody scheme to the February 2010 management plan. Official first-cycle and later comparative monitoring reports retain the ENC3 Chioggia assignments for the 2011 observations, including the three stations producing the sixteen false positives. Their exact input coordinates intersect ENC3 in the pinned vector layer. This supports lagoon-parent coherence screening for this dataset. Internal waterbody borders disappear in the parent union.

The later vector edition is not certified as vertex-for-vertex identical to the 2011 shoreline. The review does not certify historical individual-waterbody membership, other lagoon extents, or ISTAT 2026 administrative boundaries. The manifest retains this scope, source dates and evidence URLs. The 100 m review margin is unchanged, and near-boundary records remain uncertain. Source coordinates and locality values are not corrected.

Preparation is offline and separate from validation:

```powershell
Rscript --vanilla tools/build-italy-veneto-references.R <new-local-root> <pinned-archive-folder> [existing-global-reference-root]
```

Download the exact archives listed in the source catalogue and verify their hashes. A changed WFS archive requires a reviewed catalogue revision; the builder never silently accepts it. The target must be outside synchronised storage and must not already exist. Builds use a separate staging folder and publish only after verification. An interrupted staging folder is not an installed bundle.

The builder creates `places_4326`, `places_3003` and `places_3004`. Reference transformations use explicit stages and regional EPSG datum operation identities: mainland 1660, Sicily 1664, Sardinia 1662. Ballpark, unavailable and unknown-accuracy operations are rejected. Sources, archive members, prepared layers, repairs, actual pipelines, direction, axis handling, operation accuracy and software versions are recorded. Original dataset values are never transformed by these steps.

When a base reference root is supplied, its verified country/land/lake/disputed layers are retained. The locality products combine both source datasets in each CRS: corruption of either source invalidates that entire CRS locality product, while independent coordinate checks remain available. Historical saved runs retain their own snapshots.

On this workstation the installed target is:

`C:/Users/tina_/AppData/Local/ecodata/reference-cache/italy-veneto-1.1-ready`

The app suggests the 1.1 folder when installed, falling back to 1.0, when `ECODATA_GEOGRAPHIC_REFERENCE_ROOT` is not explicitly configured. An explicit environment setting retains priority; it can also be edited in Validation for an individual run. No reference is downloaded by opening the form or running validation.
