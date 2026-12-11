# Scientific name formatting

Select **Scientific name formatting** in Configuration, then click **Next**. The checks run locally without matching names against global species databases.

In Validation, choose the source table and whether names are stored in cells or in column headers. Select one or more scientific-name columns. In cell mode, each selected column has its own source mapping; optional genus and rank columns provide internal consistency evidence. In header mode, select the taxon columns individually or with an inclusive range. Explicitly excluded metadata columns stay excluded. Clear removes only the taxon selection.

Choose **Mixed ranks and morphospecies** to accept genus-level identifications and local labels. **Species-level identification required** adds completeness warnings for names without a species epithet and informal identifiers. Qualifiers such as `cf.` and `aff.` remain identification information; they are not automatically treated as misspellings.

Optional spelling comparison looks only within the confirmed mapping. It compares eligible names in the same genus and structural context at edit distance one. It suggests candidates for review and does not determine the correct name. A comparison budget limits work; coverage states disclose incomplete comparisons.

Click **Confirm name source and settings**, then **Run checks**. Changing the table, selected columns or settings requires fresh confirmation. The run freezes the source, reading configuration, rule catalogue and selected precision. Names are never changed by validation.

In Results, select **Scientific name formatting**. Counts distinguish source cells or headers, distinct original labels, labels with findings, and fully assessed labels with no formatting issues. A label can have several findings. Repeated original labels are grouped without losing occurrence counts or source locations. Open **Rule & evidence** to inspect saved source positions, code-point evidence, policy and any formatting suggestion. Suggestions are never applied automatically.

Checks cover missing names, placeholders, whitespace/import artifacts, capitalization, abbreviated genera, informal labels, uncertainty qualifiers, suspicious characters, incomplete name structures, multiple identifications/explicit notes, mapped genus/rank conflicts, inconsistent local-label variants and optional similar spellings.

The structural recogniser is deliberately limited. Authorship is preserved but not verified. Special or unsupported structures, including hybrid formulas and parenthesised subgenera, receive explicit structural non-assessment while independent character checks can still run. Neither a supported structure nor **No formatting issues detected** confirms a correct spelling, accepted taxon or correct identification.

Large runs have separate source-reading, comparison and saved-detail limits. Counts can cover all assessed items while some detail or location evidence is omitted. These omissions and partial source reads are disclosed. Old runs retain their original evidence after settings change or the repository is reopened.

Rule catalogue 1.1 also recognises case variants of `sp.` and `spp.` local labels, retaining identifiers such as `1` and `2`. A marker after a species epithet is flagged, and a rank marker immediately after the genus produces an incomplete-structure warning. Otherwise unexplained unsupported structures receive a manual-review information finding. Recognised subgenera remain unflagged. Previous saved runs retain their frozen rule catalogue.