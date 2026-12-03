# Separate date suggestions: ranking and ambiguity, Step 4

Preparation ranks the existing bounded component candidates. It does not rescan
the source or add/remove bindings. The result remains advisory and sampled:
column semantics and exact formats still require separate confirmation.

Evidence tiers are: clear component headers supported by aligned sampled values;
mixed/ambiguous header roles supported by values; header clues with conflicting
or no complete sampled evidence; values alone. Invalid named candidates stay
available above accidental numeric groups. Identifiers and measurements can
resemble dates, including four-digit years.

Aligned support is the proportion of sampled group rows with all components
matching their shapes and ranges. Empty samples report zero support, not a
confidence estimate. Missing components and conflicts are reported separately.
No recent-year preference is applied. 30/02/2020 remains a candidate; calendar
checks run later across the selected data.

A supported full-date extension is preferred over its linked month/year option
within an evidence tier. Month/year is retained. An empty/conflicting day cannot
displace a useful month/year option; standalone month/year receives no penalty.

Equal evidence ranks remain ties. Original column positions provide reproducible
display_order only. Competing IDs identify same-structure tied alternatives;
warnings preserve ambiguous roles, multiple named contexts, values-only evidence,
missing/conflicting observations and incomplete samples/searches. Different
contexts can represent distinct dates; ranking never chooses their meaning.

Original headers, positions, IDs, examples, row numbers and full/partial links
are preserved. No group is automatically selected, confirmed or saved. The
existing single-column ranking and Shiny controls are unchanged. Display and
selection of component suggestions remain a later step.
