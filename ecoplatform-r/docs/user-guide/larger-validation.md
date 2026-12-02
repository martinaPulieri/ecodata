# Validate larger datasets

Select date and coordinate fields as usual, then choose **Run validation**.
New runs allow up to **100,000 result rows per validation family**, replacing
the earlier 25,000 default. Each selected date field/group or coordinate group
contributes its own row population to the family budget. Existing saved runs
keep the budget captured when they were submitted; submit a new run to use the
updated default.

Date, coordinate and geographic evaluation use batches of 1,000 rows. The
Validation tab reports actual assessed row counts and the current stage.
Repeated stations reuse the same scientific assessment while every original
source row keeps its own identity and saved record. Cancellation discards partial
results. Database records append in batches within one atomic transaction, so
a failed batch cannot leave a partly saved assessment.

Country comparisons require a selected country name or country code. Without
either, country checks are **not applicable**. Locality comparisons run only
when a locality field is selected and its row value is nonblank. Blank values
skip the comparison even if another field has an error. No country or locality
is inferred from coordinates. Coordinate checks continue independently.

If country or locality information is supplied, its spatial comparison still
needs compatible reference data. An unavailable reference is reported for that
check; it does not prevent independent coordinate checks.

This is bounded processing, not unlimited streaming: the full scientific return
objects remain in memory. Advanced R callers can set `max_output_rows` explicitly
up to one million; smaller explicit limits remain enforced. The reader also
retains its separate byte and cell limits. Calendar validity and coordinate
conversion remain deferred.
