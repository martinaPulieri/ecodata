# Separate date suggestions: candidate groups, Step 3

Preparation now constructs proposed day/month/year and month/year groups within
each readable source table. Every component refers to an exact original header
and position. A physical column cannot fill two roles in the same group.

Explicit header roles constrain assignments. Nonempty context tokens must agree,
so sampling components are not combined with analysis components. Missing roles
can use generic headers, then numeric value clues. A separate bounded generic
search keeps additional unlabelled groups discoverable alongside named groups.
Explicitly excluded headers, such as age_years, cannot re-enter through numbers.

Ambiguous headers and small numeric values retain alternatives for review. For
unlabelled columns containing 03, 04 and 2011, both day/month assignments remain
possible. Numeric identifiers and measurements can look similar; no proposed
group confirms semantics or chooses a date format.

Each group is assessed on aligned original rows, with at most 50 sampled rows,
counts, component evidence and three distinct original tuple examples. Sparse
fields are screened on their own observations first, then sampled together.
Values from different rows are never assembled into a date. Wholly value-only
groups need some aligned complete plausible evidence. Named invalid/incomplete
groups remain visible for review and subsequent validation.

Month/year pairs remain available without inventing a day. Compatible full-date
groups are linked to each pair, with a separate flag for extensions showing
plausible day evidence. These links support later presentation; groups are not
scored, ranked or selected here. Component ranges do not establish calendar
validity: 30/02/2020 remains a candidate for later calendar checking.

Candidate construction defaults to 100 groups and 2,000 inspected combinations.
Known contexts are searched before generic combinations. Reaching a limit is
reported explicitly, with manual-review guidance. Every original column remains
available in the existing manual selectors. Identical searches are skipped.

This increment adds component_groups backend metadata only. Ranking, Shiny group
display/selection, confirmation and saving integration remain later steps. Existing
scientific checks and source values are unchanged.
