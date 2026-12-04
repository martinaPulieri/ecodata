# Text structure: whitespace, special characters and column types

After **Save and generate preview → Next**, select **Text structure: whitespace,
special characters and column types** under **Validation → Checks to run**, then use the existing
**Run validation** button. It is unchecked by default and can run alone or alongside
linkage, date/calendar and geographic checks. No date or geographic mapping is
required. Original files, headers and decoded values are never corrected or normalised.

The structural check assesses real headers and decoded cells in every readable
table of the selected registered version. Duplicate headers are distinguished by
column position. Generated names in headerless tables are not assessed as headers.
CSV/TSV/TXT delimiters, record separators, quoting syntax and file-start encoding
BOMs are handled by the parser, not reported as cell characters.

## Versioned policy: text-structure-1.1

| Rule | Diagnostic | Severity |
|---|---|---|
| STR-01 | Leading/trailing whitespace in nonblank text | Warning |
| STR-02 | Two or more ASCII spaces between nonwhitespace characters | Warning |
| STR-03 | Nonempty whitespace-only text | Warning |
| STR-04 | Unusual whitespace, including nonbreaking spaces | Warning |
| STR-05 | Unicode control/format characters, excluding tab/CR/LF | Warning |
| STR-06 | U+FFFD replacement character (possible earlier decoding loss) | Warning |
| STR-07 | Embedded tab, carriage return or newline in a field/header | Information |
| STR-08 | Mixed numeric and text representations within a column | Warning |

## Column representation consistency

Each column is profiled across all assessed data rows, independently of its header
or position. Integers, signed numbers, decimals and scientific notation are numeric
representations when they match the saved parser's decimal mark (`.` or `,`). No
thousands separator is inferred. Leading zeros, large numbers and exponent spelling
are retained exactly; numeric-looking identifiers are not declared measurements.

Outer whitespace is ignored temporarily for recognition; existing whitespace
findings remain. Empty and whitespace-only cells are counted separately and excluded
from numeric/text proportions. Literal `NA`, `unknown`, units such as `10 mg/L`,
censored expressions such as `<5`, dates and other nonnumeric representations are
text. There is no generic missing-marker substitution or value conversion.

Any column containing both numeric and text representations gets one STR-08 warning.
Neither group is assumed invalid and no majority threshold is used. All-blank or
empty columns are undetermined. This check assesses observed representation
consistency, not conformance to a declared schema type.

The summary shows numeric, text, mixed and undetermined column counts separately
from affected headers/cells. Expand **Column profiles and representative source
values** for counts, nonblank proportions, coverage and up to three exact examples
with source row numbers from each group. Up to 100 profiles are displayed; all
assessed profiles are retained in saved results even if the finding detail budget
is exhausted. STR-08 findings target a column with no fabricated data-row number.
Limited reads describe assessed prefixes only, even when those prefixes look
consistent. Old policy 1.0 runs remain readable and explicitly state that column
type consistency was not assessed.

Whitespace-only text receives STR-03 rather than duplicate STR-01/STR-02 findings.
Other applicable rules may still coexist. Embedded formatting and invisible
joiners may be intentional; findings require interpretation and do not declare a
scientific value invalid. Empty strings and literal NA are not converted to missing.
The parser still reports invalid encoding, embedded NUL or malformed quoting as
reading limitations, rather than inventing character findings for undecodable data.

Accented letters, combining accents, Greek letters, degree/unit symbols, mathematical
operators, emoji and ordinary punctuation (including #, @ and %) are allowed.

## Results and coverage

**Results → Show → Text structure findings** provides severity filtering and SQL
pagination. It opens by default for a structural-only run. Each record identifies
the source file/archive member, header or data row, one-based displayed column and
original header. Header targets have separate locators and no invented data-row 0.

Original text is displayed as escaped JSON; the **Visible** column uses markers
such as [SPACE], [TAB], [LF] and [U+200B]. Character positions are one-based Unicode
code-point offsets, not UTF-8 bytes or visual glyph positions. Up to 64 matching
character positions per finding are shown with an explicit truncation indicator.
Long original/visible display previews are bounded to 256 original code points;
the complete original remains stored in the finding and immutable input. The
general Findings view also bounds structural previews and escapes source markup.

The summary distinguishes assessed headers/cells, unique affected headers/cells,
detected findings, saved finding details and omitted details. One value may trigger
multiple rules, so finding counts are not unique-cell counts. Coverage population
units for this family are headers plus cells, rather than data rows.

The existing default budget retains at most 100,000 structural finding details per
family/run, shared across tables. Detection continues over readable values within
the full-reader quotas, so counts include findings whose details were omitted.
Omission produces Completed with limitations. Limited reads show only assessed
prefix coverage and an unknown total; unreadable/unconfirmed tables are explicitly
not evaluated. Existing reader defaults are 50 MiB per table, one million data rows
and five million decoded fields, including headers. A clean assessed prefix never
certifies an unread remainder.

Rules and hashes are frozen in the run. Saved results survive reload/restart without
rerunning checks or reading current rule files. Cancellation accepts no partial
findings. Source-integrity changes before commit discard findings/counts from the
affected source while preserving independently usable siblings.

Code: R/validation_text_structure.R (pure scanner), R/service_structure_execution.R
(typed findings and family execution), R/ui_text_structure.R (display).
This increment supports RF08 text diagnostics, generic-schema operation under RF14,
and saved structured results under RF16; it does not complete all RF08 criteria.
