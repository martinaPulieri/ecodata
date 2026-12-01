# Task 3, Step 4: Geographic Consistency Implementation Plan

> Execute inline with test-driven-development and verification-before-completion.
> User restriction: no staging, commits or pushes; stop after Step 4 for approval.

**Goal:** Independently assess country names/codes, coordinate-country consistency,
declared marine/terrestrial context and supplied horizontal uncertainty.
**Architecture:** Explicit local reference bundle and hashed manifest; pure geographic
assessments; read-only mapped execution using Step 3 coordinate prerequisites.
**Tech stack:** Existing R, sf/s2, immutable source/configuration contracts and testthat.
**Spec:** `docs/decisions/2026-11-30-geographic-validation-policy.md` (approved GEO-1.0).

## Global constraints

- GEO-05/06/07/08 only; preserve originals and recorded interpretation evidence.
- Natural Earth 1:10 million map units 5.1.1, land 5.1.1, lakes 5.0.0;
  disputed-area polygons 5.1.1 mask uncertain territorial context.
- Large reference files stay in managed local storage outside Dropbox. Manifests
  retain licences, URLs, retrieval, releases, member/archive hashes, CRS and tools.
- Explicit source acquisition only; repeated assessments are offline and verify hashes.
- Country and coastline margins default to 5,000 metres plus valid declared uncertainty.
- Use geodesic metre operations; borders/coasts/disputed regions/lakes remain uncertain.
- Unknown uncertainty stays unknown; invalid/nonpositive uncertainty blocks spatial checks.
- Land-country geometry is not an EEZ. Offshore points require explicit territorial
  expectation before a country mismatch warning can be emitted.
- No habitat inference, geographic corrections, calendar checks or Step 5 UI/persistence.

## Review focus

- Sentinel country codes (-99) versus Namibia NA, exact names/aliases, conflicting fields.
- Dateline/poles, inland lakes, near-boundary points and large uncertainty envelopes.
- Disputed/overlapping territories, unsupported/historical context and omitted islands.
- Missing/corrupt reference files, source races and independent check prerequisites.
- Cancellation, output quotas, immutable source values and reference/configuration hashes.

## Tasks

- [x] Write failing synthetic geographic tests and reference-integrity tests.
- [x] Implement verified reference loading and a versioned product/derivation manifest.
- [x] Implement country resolution and geodesic country/environment assessment.
- [x] Add read-only group execution, explicit contextual prerequisites and frozen evidence.
- [x] Generate API help and synthetic/manual acceptance; verify real pinned references.
- [x] Obtain read-only code review, fix important findings and run final regression.
- [x] Record results/limitations and stop for approval without repository publication.

## Rulings and progress

- Existing uncommitted Steps 2/3 are approved and must be retained.
- Country-name/code support is a vetted reference-derived lookup, not a claim of
  exhaustive ISO coverage or territorial/historical authority.
- Exact source country/category strings are preserved; normalised lookup keys and
  any aliases are explicit, versioned derivatives with provenance.
- Geographic screening remains relative to the frozen reference viewpoint and
  current cartographic coverage. Compatible screening is not proof of habitat.
- Review fixes: separate verified lookup availability from country geometry;
  retain complete coordinate evidence in each result row. Targeted tests passed.
- Near-shore offshore country checks remain not applicable without explicit
  territorial expectation, even where a land border is within the review margin.
- Repeat assessments reuse scientific work per frozen call, retaining all rows.
  The row quota is not a throughput guarantee; large unique-coordinate populations
  require separate performance benchmarking before Shiny deployment.
- Focused checks: 145 assertions passed (88 new consistency + 57 confirmation).
  Seven real-reference acceptance cases and isolated installed-package smoke passed.
- Step 4 complete: 1,540 full-suite assertions passed with zero failures/errors/
  warnings/skips. No staging, commits or pushes. Wait for approval before Step 5.
