# Ecological platform: local Shiny workspace

**Categorical columns** provides direct source-table and column menus, exact-value
inventories, and case/surrounding-whitespace diagnostics. **Run checks** saves the
selections and starts validation. Choose **No dictionary** or an EcoPortal
**Controlled vocabulary**; its API key is intentionally empty for now, so controlled
membership is explicitly unassessed until configured. Original values and saved
history are preserved. See the [categorical-column guide](docs/user-guide/categorical-columns.md).

This R package implements local input registration, immutable configuration revisions and SQLite processing history. Shiny supports uploading files, configuring lexical previews, running background linkage/date validation and inspecting saved results and history. See the [approved workspace structure](../README.md), [storage contracts](docs/architecture/step1-storage.md) and [validation guide](docs/user-guide/validation-results.md).

The approved guided date flow now combines **Save and generate preview** under
**Data and configuration**, with the preview directly beneath reading settings.
**Next** only opens **Validation**. Select **Checks to run** first; no checks are
selected by default. Only selected checks trigger their information review:
date checks request date fields/formats, geography requests coordinate fields,
and duplicates request named column comparisons without date-format
inference. Compatible preparation and entered choices are retained when toggling
other checks. Review the displayed fields, then **Run validation**
records relevant selections and runs only the chosen linkage, date/calendar and/or
geographic checks. Progress stays in Validation; completion opens the exact run in
Results. Unselected drafts do not block or overwrite saved declarations. Original
values are preserved. See the [validation guide](docs/user-guide/validation-results.md),
[date workflow guide](docs/user-guide/date-workflow.md) and
[architecture](docs/architecture/date-workflow.md).

**Duplicate check** supports independent named comparisons using one column,
multiple columns or the entire row. Column ranges, Select all and Clear simplify
wide tables. IDs selected for display do not exclude them from comparisons.
See [user-defined comparisons](docs/user-guide/user-defined-duplicates.md) and
the example `tools/manual-user-duplicates.R`. Historical scientific execution
APIs and saved results remain supported; their superseded editor has been removed.

**Text structure: whitespace, special characters and column types** is an additional optional
check for original headers and decoded cells. It reports whitespace, invisible/
control characters and replacement characters while allowing accents, scientific
symbols and punctuation. Results distinguish affected values from finding counts
and show character positions/code points without changing source text. Policy 1.1
also profiles numeric/text representations per column and warns on mixtures,
with counts, proportions and source-row examples. Original values remain unchanged. See the
[structural check guide](docs/user-guide/text-structure.md).

Catalogue 1.1 also recognises timestamps without timezone suffixes, such as
`2009-06-29T00:00:00`, separately from timestamps ending in `Z`. The guided flow
infers and displays this format without assuming UTC. The Validation tab shows
an indeterminate progress bar and current saved stages while work is pending.

Catalogue 1.2 adds exact **DD/MM/YY** and **MM/DD/YY** declarations. Two-digit years
remain text without a century pivot. Earlier catalogue snapshots are retained;
select the correct year width and create a new run to assess existing data.

Standalone delimited **TXT** files now share CSV/TSV automatic detection, preview,
full reading and clarification controls. Previously registered TXT inputs can use
**Detect format**, then **Save and generate preview**, to replace old unsupported evidence in a new revision. Reading
settings and date-format recognition remain separate from calendar validity.

New CSV/TSV uploads automatically detect supported encoding and separator when evidence is unambiguous. Detected settings and evidence are saved in revision 1. **Detect format** analyses current form settings into an unsaved draft; **Save and generate preview** confirms and persists it. Legacy encoding candidates require explicit selection. Decimal evidence distinguishes unique, mixed and thousands-ambiguous conventions without changing original values. Preview notices distinguish ready, partial and unreadable outcomes. See [automatic detection](docs/user-guide/parser-detection.md).

The completed Task 2A supplies versioned validation definitions,
source-scoped mapping declarations and typed result contracts, stored in immutable
configuration snapshots. It executes no validation rules and adds no validation UI.
See [contract architecture](docs/architecture/validation-contracts.md) and
[manual contract checks](docs/user-guide/validation-contracts.md). This increment
has been reviewed and explicitly approved by the user for commit and push.

The Shiny interface is in English, including clarification approvals and
removal/restoration dialogs. Source values, user-entered text and saved history
retain their original content. See the [English user guide and manual checks](docs/user-guide/shiny-workspace.md).

**Duplicate check** combines exact repeated rows, copied content with different
explicitly confirmed administrative IDs, and optional scientific-field comparison.
The exact-row part requires no scientific mappings.
It compares every decoded source field within each table, including source IDs,
and saves repeated groups with source-row numbers, counts and coverage. Case,
spaces and numeric spellings remain distinct. No records are changed or removed;
equal rows do not establish the same ecological observation when sampling context
is missing. See the [exact-row guide](docs/user-guide/exact-repeated-rows.md).

**Scientific-field duplicate candidates**, within Duplicate check, adds confirmed within-table comparison
profiles for abundance, biological measurements and environmental measurements.
Results separate exact matches on selected information, differing values in a
confirmed observation-unit context and insufficient selected information. Source IDs may differ;
replicate/sample/individual/depth/type/unit fields distinguish observations when
selected. Broad shared context is not enough to label differing individuals as
conflicts. All outcomes share one Duplicate check result view; category counts
can overlap. Original text and saved history are preserved. See the
[scientific comparison guide](docs/user-guide/scientific-duplicates.md).

Scientific duplicate profiles also accept optional latitude/longitude and datum
fields alongside locality. Available coordinate pairs constrain matching; missing
coordinates use locality with a visible less-precise flag. Unknown datum retains
coordinate constraints with an uncertain-reference flag. Precision and original
coordinate values are saved with each finding; no spatial conversion is applied.

Scientific duplicate comparisons also offer optional **Time fields**, including
split hour/minute/second columns. Times distinguish observation context exactly
as supplied, without time-zone conversion. Combined timestamps are selected once
under Date; a blank selected time is insufficient information.

## Launch the interface

Uploaded source versions can now be removed reversibly from active work and
restored from **Removed**. Files and history remain stored; removal does not free
disk space. See [removal and manual checks](docs/user-guide/workspace-removal.md)
and [schema v2 contracts](docs/architecture/workspace-lifecycle.md). Stop older
app processes before opening an existing runtime with this version: it upgrades
schema v1 automatically after making a verified backup.

From this directory, run `Rscript --vanilla tools/launch-shiny.R`, then open http://127.0.0.1:8791. ECODATA_PORT can select a different free local port; ECODATA_RUNTIME_ROOT selects persistent local, non-synchronised storage. Each browser session and background worker owns its SQLite connection. Stop older app processes before upgrading an existing runtime: this version migrates SQLite to v3 after a verified backup. Older versions cannot open v3.

## Setup

Use R >= 4.4.0. `renv.lock` records the dependencies used for verification. From this directory, install renv once and restore the project dependencies:

```r
install.packages("renv", repos = "https://cloud.r-project.org")
renv::restore(project = ".", lockfile = "renv.lock", prompt = FALSE)
```

For an already prepared development library, set ECODATA_R_LIBRARY to its path; the scripts prepend it without modifying other libraries. No project-wide .Rprofile is installed by this increment.

## Automated checks

Run in this directory:

```text
Rscript --vanilla tools/test-step1.R
Rscript --vanilla tools/check-step1.R
```

The check script stages package inputs, then runs `R CMD build` and `R CMD check --no-manual`, saving logs under evidence/step1/. The package has no compiled application code. Tests use temporary local runtime directories and real SQLite, including two independent R processes for concurrency checks, with synthetic inputs and no live reference services. See [manual acceptance](docs/user-guide/manual-step1.md) for inspectable examples.

## Minimal use in R

```r
pkgload::load_all(".")
repo <- open_repository() # local OS application-data directory, outside Dropbox
input <- register_input("/absolute/path/to/input.csv", list(title = "My input"), repo)
config <- save_configuration(repo, input$version_id, actor_id = "reviewer")
preview <- inspect_input(input$version_id, config$config_id, repo)
print(preview)
close_repository(repo)
```

Default parser choices are explicit assumptions; edit the configuration when needed. A complete edit supplies all intended fields and the current expected_revision. Never interpret `ready` inspection status as scientific validity or acquisition completeness.

The low-level register_input()/save_configuration() example above keeps explicit defaults. The Shiny upload service register_uploaded_inputs() adds automatic detection; it never rewrites existing configurations in the background.

Run `Rscript --vanilla tools/manual-step1.R` for a complete synthetic example with two revisions, lifecycle events, restart and backup. The script prints the created runtime path and saves evidence there. All source code functions have generated R help pages, for example `?register_input`, `?save_configuration` and `?submit_operation`.

## Review status

The user approved publication of reversible workspace removal, including its
code, tests and documentation. See the [removal verification summary](docs/verification/2026-11-24-workspace-removal.md)
for executed checks, scope and operational limits.

The user approved publication of input registration, the Shiny interface and automatic format detection, including tests and documentation. See the [verification summary](docs/verification/2026-11-24-foundation-shiny-detection.md) for scope and executed checks. Generated evidence and runtime data remain local; future implementation increments still require their own approval.

## Step 2B: complete reading and independent prerequisites

The read-only services read_validation_tables() and
assess_validation_prerequisites() prepare complete populations independently of
the Shiny preview. They preserve source strings and descriptor key indices,
reject stale mapping schemas, and separate linkage from date prerequisites.
ready denotes prerequisite readiness; zero rows have been scientifically checked.

See [architecture](docs/architecture/full-table-prerequisites.md),
[manual checks](docs/user-guide/full-table-prerequisites.md) and
[verification](docs/verification/2026-11-25-full-table-prerequisites.md).
The user approved publication of this increment on 25 November 2026.

## Missing-information clarification

The Missing information tab asks for dataset-specific prerequisites and shows
unapproved suggestions. Review an exact answer, then approve it to create one
versioned configuration with source-bound provenance. Cancelling saves nothing.
Independent fields remain available; an explanatory source-repair note leaves
its blocked prerequisites pending.

See the [operator guide](docs/user-guide/clarifications.md),
[service architecture](docs/architecture/clarifications.md) and
[verification results](docs/verification/2026-11-25-clarifications.md).
The user approved publication of the implementation on 25 November 2026.

## ZIP collections without a descriptor

Ordinary ZIPs with CSV/TSV/TXT members are now read independently when meta.xml is
absent. Per-member format/header settings and user-declared table relationships
use the clarification approval workflow and versioned configuration receipts.
Ignored sidecars are listed without execution. Proposed counts remain distinct
from confirmed populations. Present invalid descriptors are not bypassed.

See [operator guide](docs/user-guide/plain-zip.md),
[architecture](docs/architecture/plain-zip.md) and
[verification](docs/verification/2026-11-25-plain-zip.md).


Publication approval (25 November 2026): the user approved committing and pushing
Step 2B, clarification workflow and ZIP support without meta.xml to martinaPulieri/ecodata.
Final combined verification: 772 assertions, zero failures/errors/warnings/skips; installed-package Status: OK.

## Step 2C: exact linkage

The read-only run_linkage_validation() service now executes the declared/
approved archive relationship checks with typed per-measurement outcomes,
findings, coverage and multiplicity. compare_linkage_key_scope() provides a
separate provisional ID/namespace diagnostic without adopting a mapping.
The supplied OBIS snapshot does not require dataset_id + id to obtain unique
targets; its real settings and semantic mapping remain subject to approval.

See [verification](docs/verification/2026-11-25-linkage-engine.md),
[manual guide](docs/user-guide/linkage-engine.md) and
[architecture](docs/architecture/linkage-engine.md).
The user approved publication of this implementation on 25 November 2026.


Publication approval (25 November 2026): the user approved Step 2C code, tests,
updated plan and documentation for commit/push to martinaPulieri/ecodata.
Verified suite: 928 assertions with zero failures/errors/warnings/skips; installed-package Status: OK.

## Task 2D: lexical date recognition

`run_date_validation()` recognises the enabled numeric date, partial-date,
timestamp, interval and named split-component formats independently per mapping.
It preserves original text, undocumented day/month ambiguity, observed widths,
descriptor/user provenance and pinned catalogues. Summaries reconcile all six
statuses; calendar validity and value conversion are outside this increment.

Existing catalogue snapshots remain unchanged. `date-patterns-1.0` is available
through the optional `pattern_version` argument to `new_validation_spec()`;
historical 0.1 configurations remain executable with their original hashes.

See [architecture](docs/architecture/lexical-dates.md),
[manual guide](docs/user-guide/lexical-dates.md) and
[verification](docs/verification/2026-11-26-lexical-dates.md).
Run `Rscript --vanilla tools/manual-dates.R` for a synthetic demonstration.
Results persistence and the Shiny validation/results interface remain Task 2E.
The user approved committing and pushing the implementation, tests and updated
documentation on 26 November 2026.

## Task 2E: run validation and inspect saved results

The **Validation** tab queues an exact source/configuration snapshot and starts
a supervised background worker. Linkage and date-pattern families report progress
independently. **Results** provides persisted summaries, coverage explanations,
filtered/paginated row details, findings, check records and frozen provenance.
Saved runs remain accessible after restart, later configurations and reversible
source removal. **Cancel run** discards partial scientific output; stopped-worker
recovery checks process identity before recording interruption.

Source byte verification happens in the worker. Final scientific records and
terminal progress commit atomically with one bulk append per normalised table.
Generic operation APIs route validation into the managed request workflow;
pre-v3 intent records can be explicitly cancelled without inventing a snapshot.
The installed callr/ps worker dependencies are already pinned in renv.lock.

See [architecture](docs/architecture/persistent-validation.md),
[operator guide](docs/user-guide/validation-results.md),
[traceability](docs/requirements/persistent-validation-traceability.md) and
[verification](docs/verification/2026-11-26-shiny-validation.md).
Run `Rscript --vanilla tools/manual-validation.R` for a synthetic demonstration.
The user approved committing and pushing Task 2E, the guided date workflow and
timestamp/progress fixes on 27 November 2026. Final verification: 1,235 assertions,
zero failures/errors/warnings/skips; installed-package Status: OK.
