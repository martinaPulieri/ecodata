# Date controls visible from startup

Approved behavior: show Date structure, Date field, Date format, Century policy,
Century range and Cutoff value as soon as Date information opens. Preserve the
paired field/format and policy/range rows. Keep Unspecified as the default.

The form now supplies disabled placeholders in its first response, before
dependent Shiny outputs bind. Century controls remain mounted. A packaged
JavaScript handler enables native and selectize inputs when their prerequisites
apply without changing their values. Split-date formats wait for every required
component, and component drafts are retained separately for each structure.
Calendar interpretation and saved mapping contracts are unchanged by this UI work.

## Browser checks

Restarted the local app at http://127.0.0.1:8911/ with its existing runtime and
used the labelled synthetic century-policy-example.csv. Generated a bounded
preview; no scientific check was run and no date-policy edits were saved.

Verified in the running app:

- Clearing Date field leaves all six controls visible; dependent controls are disabled.
- Selecting the saved DD/MM/YY field enables Century policy with Unspecified selected.
- Fixed century enables only Century range; Explicit cutoff enables only Cutoff value.
- A cutoff draft of 25 survives changing to a split structure and returning.
- Split Date format starts disabled, enables after all three components are selected,
  and component selections survive a structure round trip.
- At 1280 pixels, field/format and policy/range pairs have equal vertical positions
  and separate horizontal positions. The normal narrow viewport stacks the controls.
- The temporary viewport override was reset and the app left open in Date information.

## Review and regression evidence

A read-only reviewer identified split-format prerequisites and component draft
retention gaps. Both were addressed and the follow-up review had no remaining findings.

Initial red tests demonstrated missing controls in the first response. Subsequent
checks exercise initial visibility, disabled states, drafts, saved selections and
split-structure round trips. The component selection assertions inspect options
inside optgroups as well as direct options.

The complete suite runs against a frozen copy at
`tmp/date-controls-visible-final-verification/ecoplatform-r`. Evidence is retained
in `tmp/date-controls-visible-regression-2026-12-10`; source-manifest.json compares
the six changed source/layout/test files with that copy. The installed-package
check is recorded in `tmp/date-controls-installed-smoke.log`.

The full run exposed one old escaping-test assumption that the form contains no
application script. The revised test verifies the exact bundled script and then
retains the checks against source-injected scripts and images. Its complete rerun
passes 24 assertions. No implementation change was needed for that failure.

Replacing that initial file result with its passing rerun gives:

| Check | Result |
|---|---:|
| Test files executed | 117 |
| Passing assertions | 5,145 |
| Failures / errors / test warnings / skips | 0 / 0 / 0 / 0 |
| New date-control assertions | 40 passed |
| Installed package smoke | Passed |
| JavaScript syntax / git diff whitespace | Passed |

This is a full-suite result with one affected-file rerun, not a second full-suite
invocation. final-summary.txt and final-results.rds contain the final evidence.
The initial logs and exact rerun test source are retained. The parent R process
emitted locale startup notices; test workers reported zero test warnings.
The six files in source-manifest.json were checked again at completion and still
match the tested snapshot. The application was restarted and browser-verified.
