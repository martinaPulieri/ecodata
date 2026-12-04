# Automatic encoding and separator detection

## Using the application

For a new CSV/TSV/delimited TXT upload, press Register as usual. The first configuration applies supported encoding/separator evidence automatically and displays a detection summary above the parser controls. No manual settings are required when both components are unambiguous.

Standalone `.txt` tables follow the same byte-based detector, preview and full
reader as CSV/TSV. A suffix does not establish an encoding or separator; prose or
ambiguous structure still requires review. For a TXT already registered by an
older release, select the latest revision and click **Detect format**, then
**Save and generate preview**. The new revision replaces the old unsupported
detection evidence without renaming or modifying the source.

File-format detection does not inspect date validity. For
`Groundwater_Copepod_Trait_error.txt`, UTF-8/comma detection is unambiguous despite
edited dates. A trailing space in `2025-02-19 ` is a mismatch against YYYY-MM-DD;
`2025-19-02` matches that lexical shape but requires the separate calendar-validity
check to reject month 19. Format recognition alone does not certify valid dates.

For a previously registered file, select its latest configuration in Data and configuration and press **Detect format**. This updates an **unsaved draft**, using the current visible settings and preserving explicit manual choices. Review the proposals, then press **Save and generate preview** to create a revision and record the evidence. Detection alone creates no revision or history operation. Historical configurations cannot be edited or redetected.

Manual overrides remain available. Save them explicitly as a new revision. The original detection evidence is retained separately; the summary identifies manual differences in encoding/separator instead of claiming the override was detected. Changing a dropdown alone still writes nothing.

## Venezia dataset acceptance

File: VE_12_ACTRMO0038_Dati macrozoobenthos Venezia 2011.csv.

- Encoding: UTF-16LE, identified by the FF FE byte-order mark.
- Separator: tab, the unique consistent multi-column candidate in the quote-aware sample.
- Initial configuration: revision 1 already uses the detected settings.
- Preview: 20 rows and 235 columns, with no manual parser settings supplied.
- Source SHA-256: 400b674669fbb216af1ab3836050cb4a4689aa58dc04f1d9433d6880f30afa20, unchanged by registration, detection and preview.
- A separately tested legacy UTF-8 configuration is repaired by explicit redetection into revision 2 while revision 1 stays unchanged.

Reproduce from ecoplatform-r/ with `Rscript --vanilla tools/test-autodetection-venezia.R`. Set ECODATA_VENEZIA_FILE if the original dataset is elsewhere. The script uses a fresh temporary runtime and writes only technical acceptance evidence under evidence/autodetection; it does not add the dataset to Git.

## Detection rules and limitations

Detector 1.1 reads at most 1 MiB by default (configurable up to 2 MiB), records sample size/hash and per-component evidence, and binds saved evidence to the registered resource's full SHA-256. A UTF-8/UTF-16LE/UTF-16BE BOM identifies byte order; valid UTF-8 can be applied automatically. UTF-32 BOMs remain unsupported. A manually selected encoding is used explicitly, including supported UTF-16 without a BOM.

When automatic Unicode decoding fails, Windows-1252 and Latin-1 are assessed as candidates. If they yield identical sample text, delimiter analysis can continue, but the encoding is still a **compatible suggestion requiring your selection**. If decoded text differs, encoding stays ambiguous and separator analysis waits. No legacy encoding is applied silently, and undecodable bytes are never substituted. Suggested encodings, delimiters and decimal marks appear first in their dropdowns, followed by the other choices, using the same grouping as date-column/date-format suggestions. Short notes below each field explain manual choices and ambiguity; there is no separate suggestion panel. Saved detector 1.0 evidence remains readable.

Decimal evidence is assessed separately after quote-aware field parsing. Integers and labels such as `n.r.` supply no decimal convention. Unambiguous dot/comma representations can suggest a mark; mixed marks or thousands/grouping-ambiguous values require your choice. Examples retain exact source strings and sample row/column positions. No numbers, dates, missing markers, whitespace or punctuation are converted or repaired.

For `sonda_transizione_2010_error.txt`, select Windows-1252 (Latin-1 yields the same text), comma delimiter, comma decimal mark and double-quote enclosure. Its dot/comma inconsistencies remain available for validation; the preview preserves those values. Detect uses your visible selection instead of restarting from an incompatible saved encoding.

Preview notifications distinguish saved settings from successful reading. Unreadable inputs show the attempted settings and corrective guidance, without a success notice or instruction to continue. Partially readable archives retain usable tables and list each unavailable member with its reason. Global archive path/reference safety failures still reject the archive. Preview remains bounded; successful reading is not scientific validation.

After decoding, comma, semicolon, tab and pipe are compared using the existing strict quoted-field lexer. A separator needs at least two sampled records, more than one column and consistent field counts, with exactly one viable candidate. A tie, one-column text, header-only input, malformed quoting or insufficient sample yields a review message. For a truncated sample only a final incomplete Unicode code point may be trimmed for detection; complete-file malformed bytes are never discarded.

Trimming is allowed only for structurally valid incomplete UTF-8 sequences or UTF-16 units/surrogate prefixes. Invalid Unicode bytes are never silently trimmed or substituted; an alternative legacy decoding may only be proposed for confirmation. Invalid BOM-identified Unicode remains an error. A truncated final lexical record is excluded from separator scoring, preserving quote-aware complete record boundaries; it cannot turn an ambiguous sample into a false unique match.

Only unambiguous detected components can replace unconfirmed defaults in a proposal. Explicit manual choices are preserved, with conflicting alternatives shown separately. Unresolved components retain their existing value/default and remain flagged. ZIP/DwC-A members retain declaration-driven settings. Quote conventions, scientific roles, schema, units and date interpretation are not inferred by technical format detection; date suggestions remain a separate later step.

Detection is based on a bounded sample, not proof of whole-file structural validity. It does not alter original bytes and is not scientific validation.
