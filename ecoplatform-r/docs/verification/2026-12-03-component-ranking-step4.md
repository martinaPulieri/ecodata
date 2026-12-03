# Component ranking: Step 4 verification

Approved scope: rank the existing candidate groups and handle ambiguity.
No staging, commit or push; stop before Step 5 Shiny integration.

Inspected the builder, header/value contracts, single-column ranking,
preparation, component tests and Shiny selectors. Added a standalone ranking
helper and one preparation wrapper; builder, UI, confirmations, persistence,
source values and validation rules remain unchanged.

New tests reproduced the absent helper and unranked preparation before code was
added. Initial red log outside checkout: tmp/component-ranking-red.log.
New suite: 61 assertions passed, no test failures/errors/warnings/skips.
Log: tmp/component-ranking-green.log. That initial command inherited Windows
locale startup advisories; subsequent commands explicitly set the Windows locale.

Cases: named full and linked partial alternatives; month/year only; empty,
out-of-range and unsupported day values; tied swapped numeric roles; decisive
range evidence; sampling/analysis families; duplicates; reversed input order;
named invalid versus numeric groups; mixed clues; incomplete, empty and sparse
samples; ratio ordering; impossible calendar date retained; truncation; source
integrity and absence of configuration/operation/validation writes.

Isolated package installation passed. Installed smoke passed: named full ranked
first, tied unlabelled alternatives retained, original examples exact, no saved
configuration revision, operation or validation run and unchanged source integrity.
Logs: tmp/component-ranking-install.log, tmp/component-ranking-installed-smoke.log.

Related regression first launch was rejected by Windows command parsing of a
literal pipe in an R -e argument before R tests ran; rerun uses a script file.
Related regression suite: 700 assertions passed, zero failures, errors, warnings
or skips, exit 0. Log: tmp/component-ranking-focused.log.

Fresh read-only review found no Critical/Important/Minor issues. Independent
probes covered reversal stability, mixed/conflicting full evidence, unequal
missingness and cross-structure evidence ranks. Parent full-suite verification
completed: tools/test-step1.R exited 0 with **3,408 assertions passed**, zero
failures, errors, warnings or skips. Log: tmp/component-ranking-full.log.
No source/rule edits during the run.

Final Git checks: diff --check passed, with existing line-ending advisories on
two earlier modified test files. Index empty; HEAD unchanged at
37f82e024ece2cf2efe4065294eb7b9642bd40b4. Prior approved changes preserved.
Nothing staged, committed or pushed. Step 4 complete; await approval for Step 5.
