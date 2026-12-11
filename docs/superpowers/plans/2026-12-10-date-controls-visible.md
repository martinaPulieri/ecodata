# Date Controls Visible From Startup Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans for inline execution. The user approved the proposed visible-control behavior and requested modification of the current code.

**Goal:** Show Date structure, Date field, Date format, Century policy, Century range and Cutoff value as soon as Date information opens.

**Architecture:** Keep the existing mappings, input IDs and save/validation contracts. Render disabled placeholders before a field is selected and always mount century controls. A small client-side control-state handler enables the relevant native/selectize controls without rebuilding or clearing draft values.

**Tech stack:** R, Shiny, existing jQuery/selectize, CSS and testthat; no added dependencies.

**Spec:** Approved chat proposal: Date format beside Date field; Century range beside Century policy; Unspecified default; visible dependent controls disabled until relevant; preserve saved selections and unfinished edits; no Interpretation preview.

## Tasks

- [x] Add failing Shiny/rendering regressions for all controls before field selection, disabling rules and saved/draft retention.
- [x] Implement disabled placeholders and always-visible policy controls. Enable format after field selection, century policy for YY, range for Fixed century, and cutoff for Explicit cutoff.
- [x] Retain stable paired rows at desktop widths and stacked controls at narrow widths, including split-date behavior.
- [x] Run focused tests, independent review and the project regression suite. Restart the requested local app and verify actual browser interactions.

Completed: 117 test files, 5,145 passing assertions, zero failures/errors/test warnings/skips,
including one affected-file rerun for the bundled-script escaping assertion.
Installed-package smoke, JavaScript syntax and browser interaction checks passed.
See ecoplatform-r/docs/verification/2026-12-10-date-controls-visible.md.

## Execution notes

The active checkout is tmp/ecodata-publish/ecoplatform-r. Preserve unrelated concurrent changes and existing source data. The earlier century-policy backend and calendar rule definitions are unchanged by this UI task.
