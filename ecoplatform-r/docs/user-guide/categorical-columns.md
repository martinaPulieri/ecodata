# Categorical columns: approved flow

Select **Categorical columns** under Configuration → Checks to run and use Next.
The Validation tab prepares source tables automatically and displays **Categorical
source table** and **Categorical column** directly. There is no separate Load,
Save categorical column, or categorical preview action.

Choose a column by its displayed position and original name; duplicate headers
and numeric codes such as `01` remain distinct. The form edits the current column;
other saved column declarations are retained unless that column is replaced.

## Category membership

- **No dictionary:** inventory original values, counts, proportions and source-row
  examples, and run the selected consistency diagnostics. Membership is not
  assessed; rarity alone does not establish an error.
- **Controlled vocabulary:** choose a vocabulary from the **Controlled vocabulary**
  dropdown supplied by EcoPortal. There is no Vocabulary source input. Exact
  preferred labels and concept URIs are accepted from the complete saved vocabulary
  snapshot. Synonyms, fuzzy matching, unit/date conversion and cleaning are excluded.

Under **Run membership and consistency checks**, select the consistency options:

- **Case differences** compares ASCII letter case.
- **Surrounding or repeated internal whitespace** compares spacing without changing
  original strings. For example, `Copepodite stage  III` is related to
  `Copepodite stage III`.
- **Similar labels (one added word; review)** suggests a longer label that adds
  one whole word to another label, such as `Juvenile stage` beside `Juvenile`.
  This is a conservative review suggestion, not a confirmed error or synonym.

New forms select all three options; uncheck any that are not appropriate. Run
checks saves the selected options with the column. Existing declarations without
these options retain case/whitespace checks until reviewed. Inventory and exact
dictionary membership are independent of these options. Adjacent Roman stages
such as II and III, numeric codes, and rarity are not treated as spelling errors.

Similarity uses indexed one-word prefix/suffix extensions, an ASCII added word of
at least two letters, and a base label of at least six characters. It compares with
observed labels when no dictionary is available, or with saved allowed values when
a dictionary is available. It does not perform general edit-distance matching.

The EcoPortal API key is deliberately empty. Until a connection is configured,
controlled-vocabulary runs still save the selection and inventory the column, but
finish with limitations and a saved **Controlled vocabulary not assessed** issue.
They do not invent a dictionary or treat unassessed membership as a pass. No
network request is sent with an empty key. No dictionary mode remains usable.

## Run checks

**Run checks** validates the current selections, saves them in an immutable
configuration revision with any other selected date/geographic/unit settings,
then submits that exact revision for background validation. The categorical
settings create no revision or run while merely editing the menus. Invalid or
stale form/source selections are rejected before saving. Unselected categorical
drafts neither block other checks nor overwrite prior declarations. Repeated Run
clicks cannot silently create duplicate runs from the same submitted form.

Original research files and values are preserved. Source/configuration switches
invalidate old editor tokens. Changed reading settings or schemas require review
of the affected saved declarations; history remains unchanged.

## Results

Open Results → Categorical columns. Findings distinguish case, surrounding
whitespace, combined formatting variants, unlisted values, empty values and
whitespace-only values. Expand **Check summary & coverage** for counts and reference
availability. Expand **All saved records & classifications** for exact-value
inventories, proportions and up to five source-row examples per distinct value.

Case diagnostics fold ASCII letters only; other Unicode spellings remain exact.
Whitespace keys trim surrounding whitespace and collapse internal whitespace for
comparison only. Membership labels/counts remain separate from visible consistency
labels/counts. Consistency counts can overlap. Formatting groups use a unique
most frequent eligible spelling as a comparison value; that spelling is not
reported as another relational warning. With whitespace checks selected, reference
spellings must have standard spacing. Ties remain ambiguous, and direct whitespace
problems are still reported. Comparison values do not establish valid membership.
Literal
`NA`, `unknown` and `0` remain ordinary source values. Comparison examples are bounded
to five labels, and saved source-row examples remain bounded to five rows per value.

Each new categorical finding shows the flagged original value, source rows and
affected count, followed by its **Comparison value** and observed occurrence count.
All exact values remain in the full inventory, including comparison spellings.
The supplied lifeStage example now produces three findings: row 6 whitespace,
row 8 case, and row 20 similar-label review. The common spellings appear only as
comparison values. Previously saved runs retain their original findings; run the
checks again to create results using the updated policy.

Controlled-vocabulary provenance includes EcoPortal acronym, submission/version,
retrieval time, reference URI, accepted-value policy and content hash. Saved runs
use their frozen dictionary, never a later live response. Incomplete retrieval,
changing page totals, unavailable services, missing credentials or exceeded quotas
cannot produce a membership pass. Existing pre-EcoPortal dictionary runs remain
readable; older programmatic dictionary APIs are retained for compatibility.

Reader limits remain 50 MiB, one million rows and five million decoded fields per
table. The default 100,000-record family budget bounds saved distinct-value and
finding detail records. Assessed counts retain omitted details; limitations are
explicit. Cancellation and source-integrity checks discard affected partial output.

## EcoPortal setup for later

New lifeStage selections suggest **Traits Thesaurus (TRAITS_THES)**. It is an
explicitly configured reference choice and remains visible with an empty key;
its presence does not mean a catalogue or dictionary has been downloaded. Existing
No dictionary choices remain unchanged. The connection badge reports the actual
catalogue state, including **API key not configured**.

TRAITS_THES offers a requested **Life-stage concepts only** or **All concepts**
scope. Run checks saves that scope with the vocabulary receipt, and reopening the
column restores it. The exact life-stage subset and SKOS concept retrieval remain
pending verification. The connector deliberately refuses to certify TRAITS_THES
membership even if a key is subsequently configured until those reference contracts
are verified. No root concept URI or allowed term list is guessed.

With an empty key, requests are skipped, membership is explicitly unassessed,
and the inventory and selected consistency checks still run. Results include a
column-level connection/assessment notice separately from value-level diagnostics.
The saved summary identifies TRAITS_THES, requested scope and availability reason.
On the supplied lifeStage example this means three value findings and one separate
not-assessed membership notice; comparison spellings do not become extra warnings.

`.Renviron.example` contains an intentionally blank `ECOPORTAL_API_KEY=` and the
HTTPS default `ECOPORTAL_API_URL=https://data.ecoportal.lifewatch.eu`. The app reads
these values from the launcher process environment. Its `--vanilla` launcher does
not automatically load a project .Renviron. Configure the environment outside the
interface when ready; do not commit a real key. Keys are sent in an Authorization
header, never in URLs, configuration snapshots, findings or displayed errors.

Live authenticated EcoPortal access remains unverified while the key is empty.
Deterministic adapter tests exercise synthetic paginated responses and failures.
The current connector limits complete retrieval to 20 pages and 10,000 accepted
strings / 1 MiB. Larger vocabularies remain explicitly unassessed rather than
using partial dictionaries.
