# Coordinates in scientific duplicate candidates

Approved request: use locality plus coordinates when available; missing
coordinates fall back to locality and matches are flagged as less precise.
Keep the existing single Duplicate check and all prior work and history.

Approach: dedicated optional latitude, longitude and per-record datum selectors
in the existing scientific profile. Reusing the generic location selector alone
cannot distinguish missing coordinate fallback from missing locality. Geographic
distance/tolerance matching would change existing exact-text semantics and is
outside this request. Latitude and longitude must be configured together; datum
is optional and compared when selected. Blank/declared missing latitude or
longitude falls back to locality. A missing selected datum retains the known
coordinate pair, compares known datums when possible, and flags uncertain
reference information. Zero remains a coordinate; no format/CRS conversion is applied.

Rows with complete coordinates must agree in locality, latitude and longitude;
known selected datums must also agree. If either row lacks latitude or longitude,
only locality is spatial evidence.
Return precise complete-coordinate groups and separate less-precise fallback
groups. A fallback group includes missing-coordinate members and at most one
known coordinate tuple, so missing rows cannot merge contradictory known sites.
Groups can overlap; unique affected rows remain a union. Bound candidate member
expansion and reject oversized scientific comparisons without partial findings.

Preserve taxon/date/time/context/type/unit/value matching, missing essential
fields, conflict approval and exact/copied-source rules. Freeze catalogue 1.3;
old snapshots retain their earlier interpretation. Saved per-group precision,
original coordinates and fallback explanation must be visible after restart.
No source changes, automatic field approvals, commits or publication.
