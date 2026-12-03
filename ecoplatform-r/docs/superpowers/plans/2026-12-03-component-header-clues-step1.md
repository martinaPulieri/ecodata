# Separate date suggestions: Step 1 component header clues

**Authorisation:** Approved proposal, Step 1 only: recognise component headers
broadly after inspection. No commit/push; stop before sampled-value assessment.
No group construction/ranking or Shiny selector changes in this increment.

**Inspection:** date_header_clue handles complete-date names. The old split rule
in suggest_date_mappings requires exact day/month/year labels and all three roles.
prepare_date_information already emits per-position format hints. Keep those
existing behaviours while adding independent component-header metadata for the
later group recogniser; do not make day/month columns standalone date fields.

**Design:** New R/date_component_headers.R provides a comparison-only normaliser
and date_component_header_clues(header). Match complete role tokens and common
component abbreviations across case, separators and camel/acronym case, including
English/Italian and common French/Spanish labels. Preserve context tokens and
multiple possible roles rather than choosing an ambiguous assignment. Handle
day-of-month/month-of-year phrases as one component, and exclude explicit weekday,
day-of-year/Julian-day and elapsed/duration/count/age meanings. Single letters
are too ambiguous to assign a role. Abbreviations such as MM remain provisional
clues, requiring context/values in later steps.

Attach versioned component_header metadata to each prepared date field, keeping
original header and positional ID exact. No values are read or changed by this
helper; no date format, semantic role, group or confirmation is assigned.

- [x] Tests first: broad labels, context, phrase handling, ambiguity, misleading
  substrings/durations, blank/duplicate headers, positional evidence and no writes.
- [x] Implement helper and preparation metadata only.
- [x] Focused regression tests, one read-only review, isolated install/smoke and
  full suite; document evidence and stop for approval before Step 2.

## Ledger

Baseline: previous full suite passed 3,048 assertions. Preserve all approved
uncommitted date-suggestion work. This step intentionally does not populate split
selectors; the approved proposal assigns that to later grouping/UI steps.

Initial new tests passed 138 assertions; initial related suite passed 478. Review
found article-bearing calendar phrases; 10 regressions reproduced the issue and
the fix passes the final new suite of 148 assertions. No other review finding.
Full suite running with log outside checkout: tmp/component-header-clues-full.log.
Do not edit R/rule files until it finishes. Remaining: installed smoke, full suite,
verification/Git checks and stop before Step 2. No staging, commit or push.

Task complete: isolated install/smoke pass. Full tools/test-step1.R passes 3,196
assertions with zero failures/errors/warnings/skips (exit 0). Final git diff --check
passes; index empty and HEAD unchanged at 37f82e024ece2cf2efe4065294eb7b9642bd40b4.
No staging, commit or push. Verification record:
docs/verification/2026-12-03-component-header-clues-step1.md. Stop for user approval
before Step 2; no component values, groups or UI assignments implemented here.
