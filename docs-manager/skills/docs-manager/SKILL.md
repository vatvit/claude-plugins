---
name: docs-manager
description: Use when creating or maintaining a markdown documentation set treated as a product: per-folder _index.md navigation, link and anchor checks, its conventions (single source of truth, cross-links), diagrams kept as text beside their docs. Activate on "update the docs index", "check doc links", "is this doc too big", "too many files in the docs folder", "search the docs", "find in the docs", "confirm this doc", "verified docs", "move, rename or split a doc", or after adding, moving or removing docs. Diagrams: "add a diagram", "explain this with a picture", "is the diagram still accurate", "bless the diagram", and before drawing or changing an ERD ("draw an ERD", "diagram the data model"). External reference material under docs/: "catalogue the external docs", "ingest these documents", "NO CARD", "extract the external document", and before answering from a vendor spec, contract or spreadsheet kept there. The agent instruction file, and before adding to it: "CLAUDE.md is too long", "clean up AGENTS.md", "where does this rule belong". A legacy project: "onboard a legacy project", "survey the existing docs", "gather the scattered docs into docs/", "/docs-manager:docs-manager init".
version: 1.12.0
---

# Docs Manager

Maintain a markdown documentation set as a **product**: navigable, consistent, DRY, and always
reflecting the project's *current* state. Provides a runtime-free shell tool plus the conventions
that make it work.

## Commands

The skill takes one argument:

| Argument | Does |
|---|---|
| `init` | Onboard a legacy project: **Onboarding a legacy project** below |
| _(none)_ | Whatever the request asks for, by the sections below |

Any other argument: say which ones exist, and do nothing else.

## Conventions (docs-as-product)

- **Docs reflect the ACTUAL current state**, not history. Historical context (changelogs, "we used
  to…") belongs in task/issue files, not in `docs/`. Link to them if needed.
- **A decision is split in two.** The final decision and its consequences are current state: they
  live in `docs/`, in the doc the decision governs. The discussion that reached it — the options
  weighed, the ones rejected and why — is history and stays in the task or issue that made it. When
  the project keeps tasks, the doc links to that task, so the reasoning is one link away, never copied.
- **Change → update docs in the same change.** Stale docs are a defect.
- **Consistency on every edit.** When you change a doc, review related docs (follow `_index.md` and
  cross-links) and reconcile anything that no longer agrees. The edit isn't done until they agree.
- **DRY — define once, link everywhere.** Each fact/term/decision has one canonical home; everywhere
  else cross-links to it. Cross-links + shared terms are the "variables." A doc depends on the
  canonical source: link to the decision, never restate it (SOLID's *D*).
- **Single glossary** of canonical terms; use them verbatim, no synonyms.
- **SOLID for docs** — the rest of it, for how the set is organised:
  - **S** — one doc, one purpose, one audience. Each folder's `_index.md` `description` states the
    folder's single purpose; a doc that serves two purposes is split.
  - **O** — grow the set by adding docs and links, not by rewriting a settled doc.
  - **L** — docs of one kind (decision, how-to, architecture) follow one shape, so any of them reads
    the same way.
  - **I** — readers get entry points that fit them (an `_index.md`, a how-to), never one mega-doc that
    everyone must read.

## Required structure

- **Frontmatter on every doc and `_index.md`:**
  ```yaml
  ---
  title: Short title
  description: One line — harvested into the parent _index.md listing.
  ---
  ```
- **Every folder and sub-folder has an `_index.md`.** It carries a generated `AUTO-INDEX` block that
  lists the folder's sub-folders (name + description) and docs (filename + description). Prose you
  write outside the markers is preserved; only the block between the markers is regenerated.
  Dot-entries are not docs: `.git/` (a docs folder that is its own repository), `.obsidian/`, a
  hidden file — every command skips them, and everything under them, at any depth.

## Tool

Runtime-free (`bash` + `awk` only; safe to run in restricted/Docker setups). Default root is `docs`.

```bash
# Regenerate every _index.md AUTO-INDEX block (creates missing _index.md as needed)
bash <PLUGIN_ROOT>/scripts/docs.sh index --write [root]

# Verify indexes are current without writing (CI / pre-commit) — non-zero exit on drift
bash <PLUGIN_ROOT>/scripts/docs.sh index --check [root]

# Report broken relative markdown links and #anchor targets (a heading slug or <a id>) — non-zero exit if any
bash <PLUGIN_ROOT>/scripts/docs.sh links [root]

# Diagrams — regenerate the AUTO-DIAGRAM block in every doc carrying a marker
bash <PLUGIN_ROOT>/scripts/docs.sh diagram index --write [root]
bash <PLUGIN_ROOT>/scripts/docs.sh diagram index --check [root]

# Diagrams — report ones whose watched files changed, and record a review
bash <PLUGIN_ROOT>/scripts/docs.sh diagram check [root]
bash <PLUGIN_ROOT>/scripts/docs.sh diagram bless <name> [root]

# Diagrams — run the project's own render script, if it has one
bash <PLUGIN_ROOT>/scripts/docs.sh diagram render [root]

# index --check + diagram index --check + diagram check + external check + links combined
# (+ one advice summary line, which never changes the exit code)
bash <PLUGIN_ROOT>/scripts/docs.sh check [root]

# Advice: oversized docs, crowded folders, weak descriptions — every finding, exit 0 always
bash <PLUGIN_ROOT>/scripts/docs.sh advice [root]

# Find: each hit as its doc, description and the section to read, with line range; exit 1 when nothing
bash <PLUGIN_ROOT>/scripts/docs.sh find <term>… [--in <folder>]

# Record that someone confirmed a doc's current text; list each doc's tier (see Who confirmed a doc)
bash <PLUGIN_ROOT>/scripts/docs.sh verify <doc>… --by <actor>
bash <PLUGIN_ROOT>/scripts/docs.sh tiers [root]

# Move or rename docs or folders, from the project root; every link re-pointed (see Moving docs)
bash <PLUGIN_ROOT>/scripts/docs.sh move <old> <new> [<old> <new>]… [--skip <dir>]… [--also <dir>]… [--rewrite-mentions]

# Split a doc: its heading tree with sizes, then the cut by a plan (see Splitting a doc)
bash <PLUGIN_ROOT>/scripts/docs.sh split --outline <doc>
bash <PLUGIN_ROOT>/scripts/docs.sh split <doc> --plan <tsv> [--folder-description <text>] [--dry-run] [--skip <path>]…
```

Notes:
- `index` processes folders **deepest-first**, so a parent index picks up freshly-written child
  descriptions in a single pass. Run is **idempotent** — re-running makes no further changes.
- Newly created `_index.md` files get a `description: TODO` placeholder — fill it in, then re-run so
  the parent listing updates.
- The tool is mechanical (no LLM tokens). For *semantic* consistency review across many docs, read
  via the `_index.md` tree and delegate bulk reading to a sub-agent so file dumps stay out of context.

## Advice

The docs set is organised for Claude first: it finds a doc by grep, then reads it, often whole, and picks
between docs by the index line. So a large doc is paid for on every read, and a vague description sends it
to the wrong doc. `docs.sh advice` reports both kinds of trouble; each finding has its measure, threshold
and what to do. It is advice: it never fails anything.

| Key (folder card) | Default | Finding |
|---|---|---|
| `advice-doc-chars` | 15000 | a doc with more characters (the whole file) — its largest `##` sections are the split candidates |
| `advice-doc-sections` | 8 | a doc with more `##` sections — several purposes in one doc |
| `advice-folder-files` | 20 | a folder listing more entries (sub-folders not counted) — groups of names that could be sub-folders |
| `advice-desc-words` | 4 | a description with fewer words; missing, `TODO` and duplicates are always reported |
| `advice-desc-chars` | 200 | a description longer than one index line |
| `advice-verify` | `off` | `human`: every doc here needs a person's confirmation, and one without it is a finding; in a doc's frontmatter, that doc |
| `advice` | `on` | `off` excuses the folder and everything under it; in a doc's frontmatter, that doc |

The **folder card** is the folder's `_index.md` frontmatter (`index --write` keeps it). A key applies to the
folder and every folder under it until one sets it again; `0` turns a metric off; a bad value is reported as
`ADVICE SETTING` and the inherited one is used.

**What to do with a finding:**
- About to edit a doc or folder that advice flags → propose the split or regrouping to the user, with the
  sections or groups the finding names. **Never split or move docs unasked.** Once agreed, regroup with
  `docs.sh move` and split with `docs.sh split` (**Moving docs**, **Splitting a doc** below), never by hand.
- Writing a new doc → keep it under the thresholds from the start.
- Write so grep finds the right place: file names and `##` headings that say what is there, the glossary's
  terms verbatim, one subject per `##` so a hit lands in a section that can be read alone.

## Who confirmed a doc

A page the user checked and a page nobody read look the same. Two optional frontmatter fields tell them apart:

```yaml
generated: { by: agent:claude, at: 2026-12-30T10:00:00Z }        # who made the text, when its meaning last changed
verified:                                                       # written only by `docs.sh verify`
  - { by: human:jane, at: 2026-12-30T11:00:00Z, digest: 123 }
```

The **tier** is derived, never stored: *human-reviewed* (a current event by `human:…`), *machine-confirmed* (current
events by others only), *unverified*. An event stops being current when the doc's text changes. Generated blocks, blank
lines and link targets do not count, so `index`, `diagram index` and `move` leave a confirmed doc confirmed; a
reworded sentence, or a path in prose, does not.

- **Never confirm on your own.** Run `verify --by human:<id>` only when that person said they checked **this** doc;
  "looks good" about the work in general is not that. The id is the one they give for it: ask once, and never take it
  from git, a login or an email. Never edit `verified:` by hand, and never re-record to silence a finding.
- **`generated`: write it where the project uses these fields** (some doc has one, or the user asked). Set it on a
  doc you write, and renew `at` (UTC, from `date -u`) when you change what a doc says, not for a typo or a link.
- **Answering from a doc**: `find` shows its tier in brackets. When the answer matters and the doc is unverified or
  *changed since* a confirmation, say so with the answer. A doc without the fields shows nothing; do not remark on it.
- **After changing a confirmed doc**, tell the user its confirmation no longer covers the text, and show what changed.
- **Ask for confirmations only where the project wants them**: `advice-verify: human` in a folder card (decisions,
  requirements) or in one doc. `advice` lists what is missing there, and any confirmation the text has outgrown.

## Moving docs

`docs.sh move` moves or renames docs, and whole folders, in one batch, run from the project root. Never move
a doc with `mv` or `git mv` alone: every relative link to it, and its own links, break.

```bash
bash <PLUGIN_ROOT>/scripts/docs.sh move docs/setup.md docs/ops/setup.md docs/api docs/ref/api --skip tasks
```

- **Rewritten:** every relative link in every `.md` of the project (inline and `[label]: dest`), anchors kept;
  the moved docs' own links; an external file's card moves with it. `git mv` for tracked files. The indexes
  are regenerated, and a new folder's `_index.md` gets `description: TODO`: fill it in, then `index --write`.
- **Reported, not rewritten:** a project path in other text, as `REVIEW: <file>:<line> names <old>, now <new>`
  (code comments, `CLAUDE.md` prose, configs). Fix each one, or run again with `--rewrite-mentions`, which
  rewrites only whole paths (`mydocs/a.md` and `docs/a.md.bak` are left alone).
- `--skip <dir>`: a folder whose files keep the paths that were true when written (task history, a changelog).
- `--also <dir>`: a folder outside the project to scan, such as the agent's memory; only ever reported.
- A batch is checked before anything moves: a missing source, an existing destination or a path outside the
  project refuses the whole run. Afterwards, `links` output (still-broken links) closes the run.

## Splitting a doc

`docs.sh split` moves headings out of a doc into parts; the doc stays as the hub. The script does the cutting
and every re-pointed link; what moves, the part names and descriptions are yours to plan, and the user's to agree.

1. `docs.sh split --outline <doc>`: one row per heading, `line  level  subtree chars  own chars  path`. The
   largest subtrees are the candidates; advice names them too.
2. Write the plan, one row per part, tab-separated: `<path as printed><TAB><part name><TAB><description>`. The
   part becomes `<doc-dir>/<doc-name>/<part>.md`, its heading the `#`, its subtree shifted up with it. A heading
   inside another moved one may be its own part: it leaves a "See …" line linking to it in its parent. One heading per part.
3. `--dry-run` prints each part and every anchor whose file or name changes, and writes nothing. Show it.
4. Run it. A new parts folder needs `--folder-description` (its card; never `TODO`). The hub keeps its
   frontmatter, intro and unmoved headings, with a list of the parts where the first one was; links to the doc
   itself stay valid. Every link to a moved anchor is re-pointed in every `.md` of the project, de-dup suffixes
   included (`#example-1` may become `#example`); the parts' own relative links are re-relativised; a path with a
   moved anchor in other text is a `REVIEW:` line, as with `move` (`--rewrite-mentions`, `--skip`, `--also` too).
5. Afterwards: read the hub's intro, which may now promise what moved, and fix it in prose.

## Finding things in the docs

To look something up in the docs set, run `docs.sh find` instead of grep. Each term is an extended regular
expression, case-insensitive; **several terms must all meet in one section**, which grep cannot do. It
prints the folders and docs whose descriptions match, then each hit as its doc, the doc's description and
the section to read with its line range: `## Retry (9–14) · 2 hits · 9: <line>`. Read exactly those lines
(Read with offset and limit), not the whole doc.

- **The query carries the synonyms.** Put them, and the word in the docs' other language, into one term
  with `|`: `'retry|повтор|backoff'`. Unsure of the canonical term → the project's glossary first; the docs
  use its terms verbatim. A `.` matches one byte, so for a non-ASCII letter use `.*` or a class.
- **Its answer is final for those words in that folder.** Do not grep the same words again to double-check.
  A next search always changes something: other words (take them from the descriptions `find` printed,
  also after `nothing in …`), fewer terms, or another place (`--in`, the code).
- **Too many sections** (`… N more sections`) → add a term or narrow with `--in`.
- **Remote documents** (Drive files, Claude Artifacts): `find` searches their cards, never their local copies
  or the provider. With the remote-docs plugin installed, run `remote.sh find` with the same terms too: it
  searches the local copies in the same format and prints the provider queries.
- **An answer found outside the docs is a docs gap**: say so, and propose the doc or section that should
  hold it.

## Diagrams

When prose is doing a picture's job — a flow, a state machine, a set of components and their
relationships — put a diagram in the doc. It lives in its own **source** file next to the doc:
`<name>.diagram.md`, frontmatter plus **exactly one** fenced code block. The doc opts in with a
marker where the picture should appear:

```markdown
<!-- DIAGRAM:auth-flow.diagram.md -->
```

Then `docs.sh diagram index --write` splices the fence in below it, between `AUTO-DIAGRAM` markers.

**Nothing is rendered and nothing is installed.** A fenced block is already drawn by the viewer
(GitHub, VS Code, JetBrains, Obsidian), so the fence is copied verbatim and never parsed — the
language tag is the author's choice, and `mermaid`, `d2`, `dot` and `plantuml` all behave
identically. Prefer `mermaid`: it has the widest free viewer support.

A standalone artifact (`.svg`/`.png`/`.pdf`/`.webp`/`.html`) is optional and comes from a render script the
**project** supplies at `<root>/.docs-manager-render`. Its absence is a supported state, not a
fault to diagnose — so "nothing is rendered" is never on its own a problem to fix.

**So: read [`references/how-to-render.md`](references/how-to-render.md) in full before setting up,
changing or diagnosing a render script**, and work from that file. This paragraph deliberately
states no part of the contract, so there is nothing here to hand-write a script from.

Two optional frontmatter keys make a diagram pull its weight:

```yaml
---
title: Auth flow
refs:                                       # what the picture points at
  api:   file:../src/api/gateway.ts "API gateway"
  store: term:./glossary.md#refresh-token
watch: [../src/auth/]                       # what the picture depicts
stamp: 4272921961                           # written by `bless`, never by hand
---
```

- **`refs:`** become a `**References**` caption of real links below the fence, validated by
  `docs.sh links`. Paths are relative to the *source*; each embedding doc gets its own href.
- **`watch:`** makes the diagram flag itself as *suspect* when what it depicts changes. `diagram
  check` reports it and every embedding doc grows a notice; `diagram bless <name>` records a review.
  **`bless` is the only thing that writes `stamp:`** — never edit it, and never re-stamp to silence
  a warning without actually checking the diagram.

**When you edit code a diagram watches**, a hook says so. Treat that as a real task: open the
diagram, check it still describes reality, fix it if not, then bless it. Regenerating without
looking is how a diagram becomes a lie the docs vouch for.

Use the canonical terms verbatim when talking about this: *diagram source*, *fence*, *embed*,
*generated block*, *ref*, *stamp*, *stale*.

### ERDs

An **ERD** (`erDiagram`) is the form for *what a model is made of* — tables, interfaces, structs or
JSON schemas alike. Its rules are non-obvious, every one of them costs a rewrite when missed, and
**none of them is checkable by any command here**: a wrong ERD passes `diagram index --check`,
`links` and `check` while telling the reader something false.

**So: read [`references/how-to-erd.md`](references/how-to-erd.md) in full before drawing or changing
an ERD**, and work from that file — not from a recollection of it, and not from this paragraph, which
deliberately lists no rules so there is nothing here to work from. It ends in a checklist; run the
checklist before `diagram bless`, and `bless` before `diagram index --write`.

Reading it is not optional for "a quick one" — a small ERD breaks the same rules as a large one, and
a shipped picture is what the docs then vouch for.

## External docs

Reference material the project did not write — a vendor PDF, a contract in Word, a spreadsheet —
lives under `<root>/external/`, and each file gets a **card**: a doc beside it saying what it
holds, when to read it, and where inside it to look. `index` lists cards; `check` reports files
with no card, cards gone stale, and cards whose file is gone.

**So: read [`references/how-to-external-docs.md`](references/how-to-external-docs.md) in full
before adding, cataloguing, moving or answering a question from an external file**, and work from
that file. This section deliberately states neither the card format nor the procedure.
**Remote cards** (`<name>.gdrive.md`, `<name>.artifact.md`: a Google Drive file or a Claude Artifact kept
with its provider) are listed in `_index.md` and their links are checked here; attaching,
refreshing and validating them is the remote-docs plugin's job.

## The agent instruction file

A project's `CLAUDE.md` (or `AGENTS.md`, `.cursorrules`, a repo-level system prompt) is read in full
before every task, so everything anyone learns is tempting to put there. That is why it ends up holding
the project's knowledge — system descriptions, module names, invariants — which is **this docs set's job**,
stated once, in the doc that owns the subject, where the user and contributors can read it too.

Nothing here can detect that: a thousand-line instruction file duplicating the docs passes `index`,
`links` and `check`, and the duplicate is the copy that drifts.

**So: read [`references/how-to-claude-md.md`](references/how-to-claude-md.md) in full before optimising
such a file, before moving anything out of one, and before deciding that a newly-learned rule belongs in
one.** Work from that file — not from a recollection of it, and not from this section, which deliberately
states no rules so there is nothing here to work from. It ends in a checklist; run it before calling the
job done.

The same reading applies to the small case — *"where does this one rule go?"* — because the small case
repeated is exactly how the large one is built.

## Onboarding a legacy project

A project that grew without this plugin keeps its docs in a README, a `doc/` folder, ADRs, notes beside
the code. `docs.sh survey` lists them as a plan and writes nothing; `docs.sh onboard <plan>` applies the
plan the user approved and builds `docs/` from it.

**So: read [`references/how-to-onboard.md`](references/how-to-onboard.md) in full before surveying,
proposing a plan or onboarding**, and work from that file. This section deliberately states neither the
plan format nor the procedure.

With the kickoff plugin installed, onboard first: kickoff's existing-project mode reads the `docs/` this
produces.

## Workflow integration (optional)

Projects using a task workflow benefit from two steps:
- **context** (first step of every task) — walk the `_index.md` tree, read related docs and the
  diagrams they embed, and record what was found *in the task file* (a `## Context` section), so a
  resumed session reads that instead of exploring the repo again. Reading a diagram counts: if it
  turns out to be wrong, that is a finding, not a detour.
- **publish/review** (docs work) — run `docs.sh index --write`, `docs.sh links` and `docs.sh check`,
  and reconcile related docs for consistency before completing.

Two ways the task workflow and diagrams are coupled, both easy to miss:
- **A diagram marker naming a task id cannot be written before that id exists.** When a review raises
  a question about a row, create the task in the same breath — otherwise the row reads as settled and
  the finding is lost. See rule 3 of the ERD how-to.
- **Editing a watched file mid-task is diagram work**, not a separate ticket: review, fix, `bless`.
