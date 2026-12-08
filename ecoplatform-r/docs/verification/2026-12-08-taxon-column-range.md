# Taxon column range verification

## Browser checks

Verified the running app at http://127.0.0.1:8801/ using the configured Venezia
copy (resource_70085a8a850d1eda7fd0bb11d49b2466). The original file is not edited.

- First=Abra alba (position 9), last=Venerupis aurea (position 235): inclusive
  range selects exactly 227 taxon columns. The preview and native selected-option
  count both report 227.
- Clear selection: count becomes zero, while date, replica, unit and coordinate
  mappings remain intact. Applying the same endpoints restores all 227 taxa.
- First=DATA PRELIEVO (position 6), last=Abra alba (position 9): preview reports
  one eligible taxon and three metadata exclusions. Expanded exclusions list
  DATA PRELIEVO, UNITA' DI MISURA and REPLICA. Apply selects only Abra alba;
  metadata selections are unchanged.
- Restoring the full range returns to 227 selected taxa. Previous scientific
  confirmation is unchecked after bulk actions; no validation run is requested.
- Selected, prospective included, and excluded column lists are collapsible.
  Individual editing remains available; selected chips have a bounded scroll area.

## Automated and installed checks

- Initial tests failed for the missing helper/UI; the manual-edit regression
  failed before the acknowledgement guard was corrected.
- Affected range/wide/confirmation/check-driven tests: 167 assertions passed.
- Final range-specific suite: 22 assertions passed, covering inclusive endpoints,
  metadata exclusions, missing/reversed/out-of-bounds endpoints, pending browser
  updates, manual editing, no implicit saves/runs, and cleared saved selections
  surviving a metadata-control remount.
- Independent read-only review found no significant new range regression.
- Installed package build/check and actual background-worker checks passed.
  The existing non-ASCII portability warning remains in seven pre-existing files.
- Full regression suite: **4,258 assertions passed**, zero failures, errors,
  warnings or skips.

Browser repository verification confirmed that the preview save appended revision
7; subsequent Apply/Clear actions created no configuration revisions or runs.
The original dataset's SHA-256 remained unchanged. Applying a range to already
confirmed settings explicitly reset the confirmation checkbox in the browser.

Unassigned source columns are not automatically recognized as taxa. Preview and
Apply exclude only metadata actually assigned in the current wide configuration.
Applying a range replaces the selection; merely changing endpoints does not.

No commit, push or merge was performed.
