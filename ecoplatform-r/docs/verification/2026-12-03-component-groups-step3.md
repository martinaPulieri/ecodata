# Component candidate groups: Step 3 verification

Date: 3 December 2026. Scope: build unconfirmed full/partial component groups.
No staging, commit or push; stop before ranking and Shiny integration.

## Inspection and implementation

Inspected component header/value metadata, preparation and legacy split mapping
discovery. Added build_date_component_groups and evidence construction, attaching
component_groups to readable table hints. Groups bind original positions/headers,
keep day/month alternatives, isolate named contexts, preserve month/year options
and link compatible full extensions. Known invalid/incomplete groups remain review
candidates. Wholly value-only groups require aligned complete plausible evidence.

Original component tuples/row IDs and source text are retained. The builder does
not assemble dates, confirm roles/formats, emit executable mappings, score/rank
groups or alter Shiny controls, saving or calendar/geographic rules. A shared
row-mask sampler refactor preserves Step 2 behaviour. Cached masks/profiles and
explicit combination/group limits bound construction; truncation is reported.

## Test evidence

Tests were written/run before implementation and reproduced the missing builder
and preparation metadata. Log outside checkout: tmp/component-groups-red.log.

Final new suite: **76 assertions passed**, zero failures, errors, warnings or
skips. Cases cover full/partial groups and links, no invented day, context isolation,
generic fallback, both numeric day/month assignments, invalid/missing components,
disjoint-row rejection, duplicate labels/positions, sparse observations missed by
table sampling, bounded search, excluded headers, stable identities, original
examples, calendar-neutral range evidence, empty named data and read-only source
preparation. Log outside checkout: tmp/component-groups-final-green.log.

Fresh read-only review found no actionable correctness/scope issue. Its optional
shared-pair coverage was added: two named day contexts retain both full-group
links to the same generic month/year pair. An additional coverage check exposed
generic header pools suppressing an extra unlabelled group; the test failed before
a bounded generic alternatives pass was added. A budget regression then reproduced
duplicate searches falsely reporting truncation; identical pools are now skipped.
Both fixes pass. Red logs outside checkout: tmp/component-groups-additional-red.log
and tmp/component-groups-budget-red.log.

Isolated package installation passed, including loading from temporary/final
locations. Installed smoke found a full sampling group and separate sampling/
analysis month-year alternatives with exact original tuples/positions, no calendar
claim or confirmation, no saved revision/operation and unchanged source integrity.
Logs outside checkout: tmp/component-groups-install.log and
tmp/component-groups-installed-smoke.log (exit 0).

Final related suite: **639 assertions passed**, zero failures, errors, warnings
or skips. Log outside checkout: tmp/component-groups-focused-final.log.

Final full suite: **3,347 assertions passed**, zero failures, errors, warnings
or skips; tools/test-step1.R exited 0. Log outside checkout:
tmp/component-groups-full.log.

Final Git checks: diff --check passed (existing line-ending advisories only),
index is empty and HEAD remains 37f82e024ece2cf2efe4065294eb7b9642bd40b4.
Prior uncommitted changes are preserved. No staging, commit or push.
Step 3 complete; await approval before Step 4 ranking.
