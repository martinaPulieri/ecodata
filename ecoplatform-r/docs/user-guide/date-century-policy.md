# Century policy for two-digit years

Date information shows Date structure, Date field, Date format, Century policy,
Century range and Cutoff value from the start. Dependent controls stay visible
and disabled until they apply. Choose the Date field and the Date format beside
it. Separate date columns require all component fields before enabling the format.
When the format uses a two-digit year (`YY`), Century policy becomes available:

- **Unspecified (default):** do not infer a century. Format matching still runs;
  calendar validity remains Not fully assessable for matching two-digit years.
- **Fixed century:** choose the Century range beside the policy. For 2000–2099,
  `24/05/11` is assessed as 24 May 2011; for 1900–1999 it is assessed as 24 May 1911.
- **Explicit cutoff:** enter the last two-digit year assigned to 2000–2099.
  With cutoff 49, 00–49 mean 2000–2049 and 50–99 mean 1950–1999. The cutoff must
  be a whole number from 0 to 98; both sides of the cutoff remain explicit.

Century range remains beside Century policy and becomes available for Fixed
century. Cutoff value becomes available for Explicit cutoff. Switching formats,
policies or date structures retains unfinished edits during the current review.

Run checks saves the policy with the date mapping and uses that saved revision.
Calendar checks use the interpreted year, including Gregorian leap-year rules:
29 February 1900 is invalid, while 29 February 2000 is valid.

The original dataset, values and headers remain unchanged. Calendar results
record the policy and interpreted year separately; no Interpretation preview is
added to the form. Reopening the saved configuration restores its selections.
Changing a format to four-digit years removes the policy from that new mapping.

New runs freeze calendar-rules-1.1. Historical runs retain their own rule and
configuration snapshots and are not recalculated when a policy changes.
