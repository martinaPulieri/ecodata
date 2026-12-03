# Date-column suggestions Step 2: recognise formats from sampled values

**Authorisation:** Step 1 approved; implement Step 2 only. No commit/push and
stop before suggestion display/ranking and separate confirmation steps.

**Inspection:** date_column_clues uses a shape regex over the first 8 nonblank
values; infer_date_format scans all distinct nonblank values independently.
The immutable catalogue and date_pattern_match already support full, partial,
two-digit-year, timestamp and interval shapes. Existing calendar/lexical
validation operates on all selected rows and must continue to do so.

**Design:** One deterministic sample of at most 50 nonblank source observations,
evenly spaced over their eligible row positions, including first/last. Preserve
original strings, original 1-based data-row numbers, eligible/sample counts and
sample-only scope. Reuse date_pattern_match with date-patterns-1.3; no new formats,
coercion or calendar checks. Count row recognition as the union of pattern hits,
not the sum of ambiguous pattern memberships. Cache repeated strings within
each sample, but retain sampled observation weights.

**Suggestion semantics:** A format is suggested only when all sampled observations
support it (with existing month-position order clues). Preserve multiple plausible
orders for 03/04/2011 and when order clues cannot resolve a shape. Record patterns
observed in mixed data, unmatched counts and three unmodified distinct examples.
Unknown, empty and misleading labels never gate value recognition. Named malformed
fields remain header candidates. Bare numeric years remain provisional semantic
clues. Header evidence and sampled format evidence remain separate.

**Boundary:** No Shiny control/ranking/confirmation changes, saved mapping/schema
changes, new calendar rules, coordinate changes or source edits. Reading/parsing
still uses the existing background full-table reader; only recognition work is
sample-bounded. Saved declarations and full validation never use a sample as a pass.

- [x] Tests first: arbitrary labels, deterministic bounded/distributed sample,
  blank/NA/whitespace preservation, ambiguity, mixed and unsupported values,
  repeated-value counts and supported partial/timestamp/interval/two-digit forms.
- [x] Implement shared sample/recognition metadata and use it in both clue and
  format preparation paths; demonstrate full validation detects unsampled errors.
- [x] Focused/full regressions, review, isolated install/smoke, docs; stop.
