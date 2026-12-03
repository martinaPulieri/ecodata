# Date-column suggestions Step 1: combine header and value clues

**Authorisation:** Approved proposal, Step 1 only. No commit/push; stop before
Step 2. Existing full/partial date validation and geographic policy stay unchanged.

**Inspection:** suggest_date_mappings currently uses substring header matching
and a regex over the first eight nonblank values. It retains a field on either
clue but its evidence reports only one. prepare_date_information independently
infers formats for all fields; the guided form restores saved selections and Run
confirms selected columns/formats together. Those later layers are outside Step 1.

**Implementation:** Add internal header normalization and evidence helpers.
Recognise case/space/underscore/hyphen/camel-case aliases for DATA PRELIEVO,
eventDate and sampling_date and existing common date names. Avoid incidental
substrings in metadata, geodeticDatum and identifiers. Keep value-based
candidates for uninformative headers and named candidates with malformed values.
Describe corroborating header/value clues separately; suggestions stay unconfirmed.
Generic four-digit numeric columns retain only provisional value-based evidence;
this step does not infer a date role from them. Preserve original headers, positions,
values, all plausible candidates and existing split-group identity.

**Boundary:** Retain the current eight nonblank sample and shape-based value
screening. Step 2 owns the distributed 50-value sample and format-recogniser
integration; Step 3 owns display/ranking; Step 4 owns separate confirmations.
No UI changes or automatic column/format selection in this increment.

- [x] Tests first: aliases, misleading substrings, combined/independent evidence,
  mixed/blank values, numeric identifiers, duplicate columns, unconfirmed state,
  original bytes and independent existing split/confirmed declarations.
- [x] Implement the minimal helper and wire suggestion evidence.
- [x] Focused and complete regressions, read-only review, documentation; stop.
