# Detailed field-count error verification — 2026-12-04

- Regression tests first reproduced the absence of detailed parser errors (38 failures).
- Final focused parser, full-reader, inspection, ZIP and Shiny tests: 317 assertions passed.
- New diagnostic-specific tests: 53 assertions, covering extra/missing fields, first malformed record, physical versus logical rows, multiline quoted fields, CR/LF/CRLF, EOF, headerless expected width, bounded escaped first-field display, UTF16/non-BMP text, bounded preview scope, unchanged input hashes and propagation through preview/validation/Shiny.
- Fresh review found that later lexical errors could hide earlier malformed-width records. A regression failed before the callback fix and passed afterward. Re-review found no further defects.
- Final complete package suite: **3,667 passed; 0 failed, errors, warnings or skips**. Command: `Rscript --vanilla tools/test-step1.R`; workspace log `tmp/field-count-full-suite-final.log`.
- Installed package smoke reproduced the exact reported dataset error: file line 159, data record 158, first field Bzs_F6, 34 expected fields, 35 found. Original SHA256 remained `8320c77983f9b940bbcc92492fa1fb79d0f0fd6572499490f58600f327f3b73f`.
- Local Shiny app refreshed at http://127.0.0.1:8797. No user dataset corrections or new user-data validation runs were performed. Existing saved results preserve their messages. Changes remain local and uncommitted.
