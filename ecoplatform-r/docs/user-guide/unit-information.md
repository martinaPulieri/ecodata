# Unit information

Under Configuration, select **Units of measurement** and any other checks, save/generate the reading preview, then click **Next**. Validation shows a single group overview with automatically proposed measurement fields and unit sources. Saved associations are also compared with QUDT automatically alongside other checks. This step does not convert values, harmonise units or assess scientific suitability.

For separate measurement sources, the overview has three columns: **Original measurement header**, **Unit and source**, and **Edit association**. Review the literal expression and open an association editor only where needed. Duplicate headers are distinguished by column numbers. A final short unit token can follow descriptive parentheses, such as depth (...) (m). Ambiguous competing sources require a choice.

When measurements share one unit column, the overview identifies that column once and lists every distinct original unit expression and its source-row count, including missing units. Each measurement uses the unit from its own row. Multiple recorded expressions are retained; the most frequent unit is never applied as a constant to all rows. **Edit shared association** changes the shared source in one place.

Mixed datasets keep separate associations in the same overview. Named pairs such as `eventDurationValue` / `eventDurationUnit` and `organismQuantity` / `organismQuantityType` are suggested for their own measurements. These specific unit columns are not automatically assigned to unrelated measurements. A generic unit column can still supply a genuinely shared measurement group. Duplicate possible sources require a choice, and existing saved associations take precedence over new suggestions.

In the abundance/biomass example, duration and organism quantity use their respective unit columns; abundance flux, biomass and biomass flux start as Unit unknown because their units are not explicitly supplied in the CSV. All five fields appear, including numeric fields containing `NA`. Common missing markers are ignored only when proposing measurement roles; original cells remain literal. Missing-only fields and identifier roles are not new automatic measurement proposals. Each source summary follows its own editor without rebuilding that editor as text is entered.

Run checks saves these separate associations and runs QUDT. Explicitly unknown units remain unassessed. Literal source expressions such as `NA` in a unit column are compared as recorded and can appear as unmatched expressions; they are not silently replaced or interpreted as valid units.

**Adjust measurement group** permits explicit field selection/exclusion. Identifier, coordinate, date, category and saved measurement-type roles are excluded from automatic measurement proposals. This is a proposal, not a semantic certification. The 227-field benthos example is supported without the former 200-item navigator restriction.

There is no unit navigator, progression bar, separate confirmation or Save unit information button. **Run checks** validates the current associations and saves them together with other reviewed check settings in one configuration revision, then submits validation with that exact revision. Invalid or incomplete edits prevent saving/submission. Editing the overview alone never changes a saved configuration or the original dataset.

Unchanged saved declarations retain their IDs, original evidence, row/type scopes, linked-source bindings and custom annotations. Existing additional declarations are retained; the primary source can be edited in the overview. Explicitly excluded fields are removed from the reviewed table's unit associations; unvisited tables and historical revisions are preserved. Outdated associations require explicit review/reset, and changed linked sources must be reassociated before saving.

The probe example uses UTF-16LE, tab delimiters and decimal commas; the benthos example uses UTF-8 CSV and decimal commas. These reading settings describe the original files and do not rewrite them.

## Unit sources

- **Inside the header:** review the proposed expression against the original header. Brackets, parentheses and suffixes are syntactic hints, not semantic unit recognition.
- **In another column:** choose the unit column associated with the selected value field. Each unit is taken from the same source row. Blanks are never filled down.
- **In metadata:** enter the exact expression, or select a registered metadata table, unit-expression column and logical data-row number. The declaration's application is confirmed by the selected measurement and type scope. Explicit measurementUnit defaults in supported archive descriptors are proposed with their descriptor reference.
- **Inside each value:** preview separation of a numeric expression and attached unit. Qualifiers such as `<` are retained; unsupported or ambiguous expressions remain visible for review.
- **As a dictionary code:** select the measurement's code column, registered dictionary table and its code/unit columns. Matching is literal. Duplicate dictionary keys, unknown codes and blank units remain unresolved rather than selecting an arbitrary unit or multiplying source rows.
- **User-supplied declaration:** enter a unit expression.
- **Unit unknown:** explicitly record that unit information is unresolved.
- **Explicitly dimensionless:** select this source when the measurement has no physical dimension; this is distinct from a missing unit.

There is no Reference / supporting evidence field. Notes are not required to save associations or run QUDT. Previously saved notes remain preserved in configuration history.

Dedicated unit rows and block labels are outside this increment. General README/PDF prose is supplied as a referenced excerpt; it is not automatically interpreted. Register tabular dictionaries and metadata alongside the measurement file in the same source version. Cross-version dictionary linking is not supported.

## Several declarations and saved review

Saved additional declarations and inclusive row/type scopes remain attached to their measurements when the overview is reopened. Unchanged shared declarations stay shared. Editing one field splits only that field from the original declaration, preserving other selected fields and their scope. Field pickers display one-based column numbers; stored positions remain zero-based.

For referenced metadata prose, an optional registered evidence file, exact section/page locator and original excerpt can be recorded. Its immutable resource identity and hash are saved with the association. The excerpt is operator-supplied evidence; the app does not automatically read arbitrary PDFs or decide that a declaration is scientifically correct.

Run checks records the displayed review in an immutable configuration revision before execution. Older revisions and original files remain unchanged. Reading/schema changes retire prior confirmation; changing settings back never revives it automatically.

The overview lists original unit expressions and source-row counts. QUDT assesses the complete applicable row scope, independently of any bounded evidence examples shown in Results. Source-row numbers are logical data rows, not necessarily physical file lines.

## Suggested Shiny acceptance checks

1. Review the header suggestions for Temperature (°C) and bodyLength_mm. Check the original header and proposed expression.
2. Edit an association in the third column. Verify that no configuration is saved until Run checks; an invalid header expression must block the run.
3. Open a shared-column table. Verify all recorded expressions and row counts; blank units must remain missing.
4. Review a metadata declaration or dictionary link. Confirm that the selected field, type scope, source table, row or code relationship matches your intended association.
5. Record an unavailable unit as Unit unknown. Run checks must retain its unresolved status rather than invent a unit.
6. Run checks, reopen the saved configuration and verify the shared mapping IDs, scopes and original measurement values are preserved.

## Automatic QUDT check and Results

Click **Run checks** after reviewing the overview. The action saves the displayed associations, then QUDT runs automatically whenever the saved configuration contains unit associations. There is no vocabulary search or Apply decision step. Units alone can run; additional selected checks run alongside it.

Shared external sources are resolved once per applicable source row. QUDT coverage still counts every measurement-row association. Repeated exceptions are grouped by expression with all affected field positions and rows retained. Inline units remain field-specific. The source-row execution budget does not multiply the same shared unit evidence by the number of fields.

The worker compares original recorded expressions across every applicable row, using the frozen QUDT 3.5.4 catalogue. Exact symbols are case-sensitive; possible spelling/case alternatives remain suggestions. No source values, headers, qualifiers or units are corrected or converted.

Open **Results → Units - QUDT**. The default list contains grouped exceptions: not found, ambiguous, deprecated, missing and not assessed. Each finding identifies the affected measurement field, original expression, source kind, affected-row count and row locations, explanation and possible QUDT identifiers. The full record retains original measurement examples. Unassessed/budget-limited mappings retain aggregate coverage and at most five row examples, without creating an assessed target for each row.

Recognised units contribute to coverage and summary counts without filling the exception list. Different recognised units are not automatically errors. Counts describe measurement-row unit associations; shared declarations can contribute to several fields. A fully assessed run with no exceptions reports **No QUDT mismatches found**. Queued, running, failed, cancelled, empty or incomplete assessments never report a successful comparison.

Older manually selected QUDT interpretations do not make an unmatched original expression pass. Valid existing custom descriptions remain annotations on unchanged source associations, including shared-field projections, and do not hide vocabulary mismatches. No new custom-decision workflow is required to run the check.

The validation run freezes the configuration and catalogue provenance/checksum. Results read saved records, not the current source or catalogue. Source/configuration/catalogue integrity changes prevent accepting misleading output. Unknown, draft, stale, unreadable and limited sources remain explicitly unassessed. The original registered dataset remains unchanged.

### Acceptance checks

1. Review a header or shared-column unit source. Click Run checks to save the associations and open Units - QUDT in Results.
2. Verify that `mm` is counted as QUDT-listed without a finding. Repeated unmatched expressions should be grouped with correct affected rows, including rows after the five-row source preview.
3. Check missing units and incomplete/stale associations: Results must show the limitation rather than a pass.
4. For inline/shared measurements, confirm that a mismatch identifies only its affected value field and retains qualifiers such as `<0.5` in the examples.
5. Reopen a historical run: its findings and QUDT provenance must remain the same. Original files and cells must remain unchanged.

The group overview supersedes the earlier long/wide pairing navigator. Implementation decisions and verification are recorded in docs/superpowers/plans/2026-12-09-unit-group-overview.md.

The group-overview test instance uses http://127.0.0.1:18920/ with a separate local workspace containing both example datasets and their correct reading settings. It runs from the frozen verification source while other work continues in the shared checkout. In Configuration select Units of measurement, save/generate the preview and click Next to open the overview; Run checks saves the reviewed associations and runs QUDT.
