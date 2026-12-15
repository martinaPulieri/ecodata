# Choose datasets for harmonisation

Open **Validation → Dataset selection** after checking your data. Select one or more datasets, then choose one exact version for each. Original datasets and saved Cleaning rounds are alternatives within the same dataset. Related files and archive tables remain together.

In **Cleaning**, click **Next** to open Dataset selection. This navigation does not select datasets or start harmonisation; choose your inputs and click Continue when ready. Next is unavailable while Cleaning is applying changes or validating them.

Removing a version from the workspace also removes it from Dataset selection and clears its selection, updating the selected count and Continue button. If other active versions of that dataset remain, they stay available without being selected automatically. When the last active version is removed, the dataset disappears from the list. Restoring a removed version makes it available again; select it explicitly to include it. Original files, history and previously saved handoff receipts remain preserved.

The list shows the latest validation run for each version's latest saved configuration, saved finding counts, and available table/row counts. Expand **Validation and source details** to inspect source filenames, acquisition declarations, configuration and run identities, and per-check coverage. Counts describe saved findings, not unique rows. Historical validation runs that did not record table-reading summaries show **not recorded** rather than inferred counts; rerunning validation records these summaries.

**Continue with X datasets** saves the exact selected versions, configuration revisions and validation baselines, verifies their source bytes, then opens the separate **Harmonisation** main page. The saved selection survives restarting the app. **Change selection** returns to the selection tab with the same choices.

Cleaning and review of every finding are optional. Warnings and coverage limitations accompany the selected input. A selected version with pending, failed or missing validation, changed configuration, unconfirmed reading settings or unreadable source tables must be addressed or explicitly deselected before continuing. Removed versions and sources that fail integrity verification cannot be handed off. No subset is silently substituted.

Harmonisation currently displays the saved inputs and their validation evidence. Variable matching, Darwin Core mapping, unit conversion, taxonomic harmonisation and other transformations remain future work. Selecting data does not approve any transformation or establish integration eligibility (RF24/RF26).

The app has no general finding-review decision store yet; this page does not invent reviewed/unreviewed counts. Saved validation findings remain independent from Cleaning approval history and selection receipts (RF16/RF19).

## Persistence and compatibility

Schema v4 adds append-only `harmonisation_selections` and `harmonisation_selection_inputs` tables. A receipt records an idempotency key, actor label, policy version, timestamp, hash-verified input snapshot and exact version/configuration/validation links. Each receipt contains at most one version per dataset. Changes create a new receipt; previous selections and original inputs remain preserved.

Upgrades from v1/v2/v3 use the existing transactional migration and create a verified pre-upgrade SQLite backup under the local runtime's `backups` folder. Previous application builds supporting only v3 cannot open a v4 database. The source files and runtime inputs are not modified by the migration. Keep the matching application build and runtime together; an older runtime backup is the recovery point, rather than a schema downgrade.

## Manual check

1. Register two small CSV datasets and validate each with Text structure. Optionally clean whitespace in one dataset and wait for its child version's validation.
2. Open Dataset selection; select both datasets and choose the cleaned child for the first. Verify the button reads **Continue with 2 datasets**.
3. Click Continue. Verify the main navigation switches to Harmonisation and both exact selected versions and validation baselines are displayed.
4. Click Change selection. Verify both checkboxes and version choices are retained. Continue with a single selected dataset, then select both again and continue; restart the app and confirm that the latest two-dataset selection is restored.
5. Change a selected version's configuration without revalidating. Verify that it needs attention before a new handoff and that the previous saved receipt remains inspectable with a refresh notice.
