# Run validation and inspect saved results

When a table contains a record with too many or too few fields, the reader reports
the physical file line (or line range for a multiline record), the data-record
number excluding the header, a bounded escaped preview of the first field, and
the expected/found field counts. The first field is contextual evidence, not an
assumed identifier. For headerless tables, the expected width comes from the first
data record. For archive members, line numbers refer to the member's content.

The first completed record with an inconsistent width stops reading; no values
are repaired or discarded. The diagnostic appears wherever that read occurs:
preview, required-information review or validation coverage. A preview still
reads only its existing bounded sample, so an error farther down may appear only
during full reading. Older saved results retain their original messages; repeat
the relevant read or validation to obtain the new diagnostic.

Use R 4.4 or later and restore the pinned dependencies with `renv::restore()`.
The background worker uses `callr` and `ps`, already recorded in renv.lock.
Launch with `Rscript --vanilla tools/launch-shiny.R` from ecoplatform-r/.
Stop older app processes before using this version on an existing runtime:
it upgrades SQLite to v3 after making a verified backup. Keep runtime storage
outside Dropbox/OneDrive. Older versions cannot open a v3 runtime.

## Run a check

1. Select a **File** and reading configuration under **Data and configuration**.
   Use **Save and generate preview**, then **Next** to open **Validation**.
2. Review date columns/formats and geographic fields as needed. The former
   Missing information tab is now named Validation; there is one validation tab
   and one visible Run button.
3. At the bottom, select **Checks to run**: occurrence–measurement linkage,
   date formats/calendar validity, coordinates/geographic consistency, and/or
   **Text structure: whitespace, special characters and column types**.
   Checkboxes start unchecked and reset when switching files. Selecting geography
   reveals the optional local reference-folder setting.
4. Select **Run validation**. An empty selection reports an error without saving
   or submitting work. Only selected families execute; unselected families neither
   require their draft fields nor overwrite their saved declarations. A run covers
   **all files in the selected file's source version**, using an exact saved snapshot.
5. Follow the progress bar and check-stage details on **Validation**. The worker
   runs outside the interactive request; other tabs remain usable. On completion,
   including completion with limitations, **Results** opens the submitted run once.
   Failures/cancellations remain visible in Validation. Switching files cancels
   automatic navigation for the previous file's run.
6. Read coverage explanations as well as counts. Completed means execution
   finished, not that the data passed. Earlier runs remain selectable in Results.

**Cancel run** requests cooperative cancellation and discards partial scientific
results. Queued runs cancel immediately. If a worker stops unexpectedly, **Recover
stopped run** becomes available when its recorded PID/birth time is proven absent.
An active worker cannot be interrupted by opening another session or pressing recovery.
Submit a new run after interruption; terminal history is not overwritten.

While queued or running, an indeterminate **Validation progress** bar displays
the current saved stage messages. It does not claim a percentage or remaining
time; it disappears once the run completes, fails, is interrupted or is cancelled.

## Read the output

- **Date classifications** preserve original values, field names/positions,
  date role, candidate formats, observed widths and missing components. An
  undocumented `03/04/2020` retains DMY and MDY interpretations. `2020-02-30`
  matches YYYY-MM-DD lexically; this says nothing about calendar validity.
- **Linkage outcomes** show exact references and target locators. Repeated
  measurements can legitimately link to one unique occurrence. Ambiguous,
  missing and unresolved references remain distinct.
- **Findings** show rule, severity, original values, affected source-row locators
  and an explanation. One repeated-key group can target multiple source rows.
- **Text structure findings** identify original headers/cells, visible whitespace,
  Unicode code points and positions. Accents, scientific symbols and ordinary
  punctuation are allowed. Column-level warnings identify mixed numeric/text
  representations separately, with counts and source-row examples; the summary
  also provides column profiles and proportions. See [policy and coverage](text-structure.md).
- **Check coverage** separates applicability, execution, known/unknown population
  and evaluated counts. A readable date field can run even when linkage is blocked.

Use **Show**, **Filter**, **Rows per page** and **Page** for SQL-backed details.
The matching-record total refers to saved detail records. Coverage separately
explains rows not materialised because of missing mappings or quotas; they must
not be interpreted as successful checks. Expand **Source and configuration
provenance** to see exact versions and hashes. History labels previews and
validation operations separately.

The default output budget is 25,000 rows per family; full-table reader limits
remain 50 MiB, one million rows and five million decoded fields per table.
These limits are disclosed rather than presenting a bounded preview as a full run.
Background execution is available, but a production workload/concurrency envelope
has not yet been qualified.

Saved results survive restart, parser revisions and reversible removal. Use
**Undo removal** to restore a just-removed version before browsing it in the
simplified workspace. Removal is blocked while any operation is queued or running.
Original files are never corrected, converted, merged or deleted by validation.

## Synthetic demonstration

Run `Rscript --vanilla tools/manual-validation.R`. It creates an isolated runtime
and a small declared archive, starts a real background worker, checks pagination,
then demonstrates removal/restoration, a later configuration and repository restart.
Set `ECODATA_VALIDATION_ROOT` to a new local directory to retain the demo for Shiny;
existing directories are refused. The script uses no research data or research approvals.

Expected saved details: seven date records (recognised 4, ambiguous 1, missing 1,
unrecognised 1); nine linkage outcomes (linked 4, ambiguous 1, missing reference 1,
unresolved reference 3); ten findings. The measurement table has no confirmed date
role and is explicitly unevaluated. Overall status is Completed with limitations.
Evidence is written under ignored evidence/shiny-validation/.
