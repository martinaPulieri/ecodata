# Restore geographic references and verify Sin_F1

Authorisation: restore the reference connection and run a new validation;
no commit/push and stop for user approval. Date: 2 December 2026.

The affected saved runs had geographic_reference.root=null. GEO-05 reported
country_reference_unavailable; GEO-06 consequently reported not_evaluated.
The running calendar preview had been launched without the geographic reference
environment setting. No scientific rule change was required.

Restored the existing verified local bundle:
`C:/Users/tina_/AppData/Local/ecodata/reference-cache/geography-step4-20261130`.
The loader verified pinned file hashes and countries, land, disputed and lookup
availability. No reference data were downloaded or modified.

Executed a new real background validation of the latest registered
Groundwater_Copepod_Trait_error.txt source with its previous exact configuration,
families and row budget, now supplying the reference root. Operation:
`operation_70d34de41422421a20583553137223e8`.

Sin_F1 is logical data row 33 (physical text line 34). Saved original values:
country=Italy, longitude=15.133, latitude=46.290, locality=Pekel pri Zalogu.
The newly saved GEO-06 outcome is finding, reason potential_country_mismatch,
severity warning. Saved separation from the declared Italian territory is
112516.164429253 metres. The corresponding normalised finding targets row 33.

The verification script asserted the saved row outcome, the normalised finding,
and unchanged source SHA-256/input integrity; it exited 0. Evidence is in
`tmp/restore-geo06-sinf1.log` outside the checkout; reproduction script is
`tmp/restore-geo06-sinf1.R`.

After confirming no pending operations, restarted only the verified preview
process on localhost:8797 with ECODATA_GEOGRAPHIC_REFERENCE_ROOT set. The launcher
is retained at `tmp/start-calendar-platform-with-geography.ps1` outside the checkout
so that this review instance can be started again with the same reference setting.
Existing runtime, inputs, configurations and older runs were preserved.

For reproducible launches from another checkout, the portable repository script
`tools/launch-shiny-with-geography.ps1` requires an explicit ReferenceRoot and
accepts RuntimeRoot and Port. It passes the reference setting to the existing
R launcher; machine-specific paths and runtime contents remain local.

Browser verification after restart confirmed the reference folder is prefilled
on Validation. The latest Results → Show: Findings visibly contains GEO-06,
warning, row:33, Italy and the original coordinates, with explanation
potential country mismatch. There is one GEO-06 finding in this run.

No production R/rule/schema change was made; this was a launch-configuration
restoration and targeted real-dataset check. No full regression rerun was needed
for this configuration-only action. No commit/push or further work performed.
