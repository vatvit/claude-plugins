# docs-manager

**Your docs don't fit in the context. They don't have to.**

Even a small project soon has more documentation than an AI agent can hold at once, and any one task needs
little of it. The hard part is keeping it all and still finding the right page. docs-manager gathers the
project's knowledge into `docs/`, keeps it in order, and gives Claude a map: it sees what exists and opens
only the part it needs.

## How Claude finds its way

Every folder has an index that says, in one line each, what its docs hold. Claude reads the index and follows
it down, or searches and gets back the section to read, with its lines. From this repository's own docs:

```
$ docs.sh find font
docs/guides/building.md — How docs/guides/<lang>/*.md become PDFs (Docker, Chromium, marked), …
  ## How it works (17–25) · 1 hits · 19: - Everything runs in Docker, in the image …
```

Claude then reads lines 17–25, not the whole doc.

## What it gives you

### Collect: bring the knowledge into one place

- **Onboarding a legacy project** — `survey` finds the docs a project already has (README, `doc/`,
  ADRs, notes beside the code, OpenAPI files, vendor PDFs) and prints a plan; nothing is touched until
  you approve it. `onboard` then builds `docs/`: moves with `git mv` so history follows, rewrites the
  links both ways, adds frontmatter, lists what stays in place, and names the docs still to write from
  the code. Run it again and it proposes nothing.
- **External docs** — drop a vendor PDF, a Word contract or a spreadsheet into `docs/external/` and
  it gets a **card**: a doc beside it saying what it holds, when to read it and where inside it to
  look (pages, headings, sheets). Cards are indexed like any doc; `check` reports files with no
  card, cards gone stale since the file changed, and cards whose file is gone — and under a changed
  file, every doc that depends on it. A `.docx` or `.xlsx` is read with `unzip` + awk (headings,
  sheets, header rows, plain text); anything unreadable falls back to a card written from what you say.
- **A method for the agent instruction file** — `CLAUDE.md` / `AGENTS.md` is read before every task, so
  it fills up with the project's knowledge, which the docs should own. The skill ships
  [`how-to-claude-md.md`](skills/docs-manager/references/how-to-claude-md.md): the instruction-vs-knowledge
  test, where each kind of knowledge goes, the block-by-block extraction procedure, a mechanical check
  that nothing was lost, and a checklist.

### Keep: hold it in order as it grows

- **Conventions** — docs reflect current state (history lives in tasks: a decision and its
  consequences sit in the doc it governs, the options weighed and rejected in the task it links to), single source of truth,
  cross-link instead of duplicate, frontmatter on every doc, and SOLID read for docs (one purpose per
  doc and folder, grow by adding, one shape per kind, entry points per reader).
- **Link checking** — finds broken relative cross-doc links, and `#anchor` links whose heading (GitHub-style
  slug, `-1`/`-2` for repeats) or `<a id="…">` no longer exists, in the same file or another.
- **Git-ignored paths are skipped** — inside a git repo, `index`, `links` and `check` leave out folders and files
  `.gitignore` excludes, so a committed index never lists what is not in git.
- **Diagrams** — a diagram lives in a text `*.diagram.md` source; the tool copies it into every
  doc that asks for it and keeps it current. Nothing is rendered and nothing is installed: a
  fenced block is already drawn by the viewer (GitHub, VS Code, JetBrains, Obsidian).
- **Diagram refs** — a diagram can point at the code, docs, tasks and terms it depicts, rendered as
  checked links and validated alongside every other cross-doc link.
- **Diagram staleness** — a diagram declares what it depicts and flags itself as *suspect* when that
  changes, with a hook that says so the moment you edit a watched file.
- **A how-to for ERDs** — entity-relationship diagrams are the one form no checker can validate, so
  the skill ships [`how-to-erd.md`](skills/docs-manager/references/how-to-erd.md) and reads it before
  drawing one: transcribe every declared prop, no empty boxes, every edge a join that could actually
  happen, plus the `erDiagram` parse traps and a checklist to run before `bless`.
- **Move and split** — rename or move docs and folders, or cut an oversized doc into parts, with every link
  re-pointed ([Move](#move), [Split](#split)).
- **Advice** — names oversized docs, crowded folders and weak descriptions, and says what to do about each
  ([Advice](#advice-doc-size-crowded-folders-descriptions)).

### Find: open only what the task needs

- **`_index.md` navigation tree** — every folder gets an auto-generated index of its sub-folders and
  docs (with one-line descriptions harvested from frontmatter). Dot-folders such as `.git/` are
  skipped, so `docs/` can be a git repository of its own.
- **Search by section** — `docs.sh find` returns the doc and the section to read with its line range; several
  words must meet in one section ([Find](#find)).

Runtime-free: the tool uses only `bash` + `awk`, so it runs anywhere (including restricted/Docker
environments where no language runtime is allowed).

## Usage

```bash
# Regenerate all _index.md files (default root: ./docs)
bash scripts/docs.sh index --write

# Verify only (CI / pre-commit) — non-zero exit on drift
bash scripts/docs.sh index --check

# Report broken relative links
bash scripts/docs.sh links

# Regenerate diagram blocks in docs
bash scripts/docs.sh diagram index --write
bash scripts/docs.sh diagram index --check

# Staleness: report suspect diagrams, and record a review
bash scripts/docs.sh diagram check
bash scripts/docs.sh diagram bless auth-flow

# Optional: run the project's own render script, if it has one
bash scripts/docs.sh diagram render

# External docs: which files need a card, record a reviewed card, file one away
bash scripts/docs.sh external status
bash scripts/docs.sh external check
bash scripts/docs.sh external stamp docs/external/vendor/spec.pdf
bash scripts/docs.sh external move docs/external/spec.pdf docs/external/vendor
# …which docs depend on a file; what is inside a docx/xlsx/pptx/odt/ods/odp
bash scripts/docs.sh external related docs/external/vendor/spec.pdf
bash scripts/docs.sh external outline docs/external/finance/budget.xlsx
bash scripts/docs.sh external text docs/external/law/contract.docx

# All checks
bash scripts/docs.sh check

# Advice: oversized docs, crowded folders, weak descriptions (never fails)
bash scripts/docs.sh advice

# Who confirmed a doc's current text, and each doc's tier
bash scripts/docs.sh verify docs/decisions/pricing.md --by human:jane
bash scripts/docs.sh tiers

# Find: each hit as its doc and the section to read (with line range); several terms meet in one section
bash scripts/docs.sh find retry backoff

# Legacy project: print a plan of its existing docs (writes nothing), then apply the approved plan
bash scripts/docs.sh survey /path/to/project > /tmp/plan.tsv
bash scripts/docs.sh onboard /tmp/plan.tsv /path/to/project
```

Pass a different root as the last argument, e.g. `bash scripts/docs.sh check documentation`.

## Doc frontmatter

```yaml
---
title: Short title
description: One line — shown in the parent _index.md listing.
---
```

## Advice: doc size, crowded folders, descriptions

`docs.sh advice` reports what makes a docs set slow to use, Claude first: a doc too large to read for one
fact, a doc with many `##` sections (several purposes in one), a folder whose index lists too many entries,
and a description that is missing, `TODO`, too short, too long, or the same as a neighbour's. Each finding
says what to do: the largest sections as split candidates, file-name groups as candidate sub-folders, the
doc whose description to rewrite. Advice never fails: `advice` exits 0, and `check` adds one summary line.

Thresholds are keys in a **folder card** (the folder's `_index.md` frontmatter), inherited down the tree;
`advice: off` excuses a folder and everything under it, or a single doc in its own frontmatter. The keys
and their defaults are in [the skill](skills/docs-manager/SKILL.md#advice), which is what Claude reads.

## Confirmed docs

An agent writes most docs, and nothing in them says whether a person has checked them. `docs.sh verify <doc>…
--by <actor>` records a confirmation in the doc's frontmatter (`verified:`), with a digest of its text. When the text
changes later, the confirmation stops counting, and `advice` asks for a new one. `docs.sh tiers` lists each doc as
human-reviewed (`human:<id>` confirmed it), machine-confirmed or unverified, and `find` shows it beside each doc that has the fields.

- **Optional.** Docs without the fields are valid, and nothing changes for a project that does not use them.
- **Mechanical edits do not void a confirmation**: a regenerated index or diagram, a link re-pointed by `move`. The
  price is that a link re-pointed by hand is not noticed. A typo fix does void it.
- **Ask for confirmations where they matter**: `advice-verify: human` in a folder card, or in one doc.
- **The id is what the person chooses to publish**; it is never taken from git or an account.
- The field names and tiers follow the [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format/blob/main/SPEC.md),
  and events written by its tools are read too; `digest` is an addition. A list must be indented under its key.

How Claude uses it is in [the skill](skills/docs-manager/SKILL.md#who-confirmed-a-doc).

## Find

`docs.sh find <term>… [--in <folder>]` searches the docs the way Claude reads them. Each term is a
case-insensitive extended regular expression, and several terms must meet in one section. Matching folder
and doc descriptions come first, then each hit as its doc, its description and the section to read with
its line range. Frontmatter, generated index blocks, diagram sources and external files are not searched;
external files' cards are. Exit 0 when something is found, 1 when nothing is (with the root's listing to
pick other words from), 2 on bad usage. How Claude uses it is in
[the skill](skills/docs-manager/SKILL.md#finding-things-in-the-docs).

## Move

`docs.sh move <old> <new> [<old> <new>]…`, run from the project root, moves or renames docs and whole folders
in one batch (`git mv` for tracked files) and re-points every relative link in every `.md` of the project:
inline links and reference definitions, `#anchors` kept, and the moved docs' own links. An external file's
card moves with it, and the indexes are regenerated. A project path named anywhere else (a code comment,
`CLAUDE.md` prose) is reported as `REVIEW: <file>:<line> names <old>, now <new>`; `--rewrite-mentions`
rewrites those too, whole paths only. `--skip <dir>` leaves a history folder as written; `--also <dir>` scans
a folder outside the project, such as the agent's memory, and only reports. The whole batch is checked
before anything moves, and a lock keeps two runs apart.
How Claude uses it is in [the skill](skills/docs-manager/SKILL.md#moving-docs).

## Split

`docs.sh split` moves headings out of an oversized doc into parts under `<doc>/`, one doc per moved heading,
with its subtree shifted up. The doc stays at its path as the hub, listing the parts where they were, so a link
to it stays valid; every link to a moved anchor, in every doc of the project, is re-pointed, including anchors
whose de-dup suffix changed. `--outline` prints the heading tree with sizes to plan from; the plan (which
headings, part names, descriptions) is Claude's, agreed with you; `--dry-run` shows the result first. How
Claude uses it is in [the skill](skills/docs-manager/SKILL.md#splitting-a-doc).

## Diagrams

A diagram lives in its own **source** file, `<name>.diagram.md` — frontmatter plus exactly one fenced
code block:

````markdown
---
title: Auth flow
---

```mermaid
flowchart LR
  browser[Browser] -->|POST /login| api[API gateway]
  api --> authsvc[Auth service]
```
````

A doc opts in by placing a marker where the diagram should appear:

```markdown
<!-- DIAGRAM:auth-flow.diagram.md -->
```

`docs.sh diagram index --write` then splices the fence in below it, between
`AUTO-DIAGRAM:START` / `END` markers. Text outside the markers is preserved; re-running changes
nothing. Edit the source, never the generated block.

The marker is the only place the link is declared — it says *which* diagram and *where* it goes — so
renaming a doc never leaves a second declaration behind. Several docs may embed the same source; each
gets its own copy.

**The fence is never parsed.** The language tag is yours: `mermaid`, `d2`, `dot`, `plantuml` all work
identically, because the tool copies and the *viewer* draws. That is why this needs no renderer, no
Node, no Docker and no install step.

Diagram sources are excluded from `_index.md` listings — they are input to a generated block,
not documents in their own right.

Drawing an **ERD**? Read [`how-to-erd.md`](skills/docs-manager/references/how-to-erd.md) first —
nothing in this tool can tell a correct ERD from a confident, well-formed, wrong one.

### References

A source can point at the things it depicts. Add a `refs:` map to its frontmatter:

```yaml
---
title: Auth flow
refs:
  api:   file:../src/api/gateway.ts "API gateway"
  store: term:./glossary.md#refresh-token
  spec:  url:https://example.com/rfc
---
```

The generated block gains a caption line below the fence:

```markdown
**References** — [API gateway](../src/api/gateway.ts) · [`store`](glossary.md#refresh-token) · [`spec`](https://example.com/rfc)
```

- **Paths are relative to the `.diagram.md` file**, like any markdown link — so there is no config
  file, and no notion of a project root to get wrong.
- **Each embedding doc gets its own href.** The same source embedded at two depths produces
  `../src/…` in one doc and `../../src/…` in the other. Write the path once, from the source.
- **The key is the label**, unless you add a quoted one. Keep the key matching your diagram's node id.
- **Schemes**: `file:` `doc:` `task:` `term:` `diagram:` all resolve as paths and are checked by
  `docs.sh links`; `url:` is emitted as-is and **never fetched**.

Why a caption list and not clickable nodes? GitHub strips Mermaid's `click` directive, so a caption
is the only form that works where people actually read the doc — and it is greppable, diffable and
visible without hovering.

### Staleness

A stale diagram is worse than no diagram, because a reader trusts it. No tool can verify that a
picture still matches reality, so docs-manager does the honest thing instead: a source declares
**what it depicts**, and the tool flags it as *suspect* when that changes.

```yaml
---
title: Auth flow
watch: [../src/auth/, ../src/api/gateway.ts]
stamp: 4272921961        # written by `bless`, never by hand
---
```

A trailing `/` means "this directory, recursively"; anything else is an exact file. No globs.

```bash
docs.sh diagram check              # report stale diagrams; non-zero exit for CI
docs.sh diagram bless auth-flow    # "I reviewed it, it is correct now"
```

When a watched file changes, every doc embedding the diagram grows a notice under it:

```markdown
⚠ *may be stale — watched files changed since this diagram was last reviewed*
```

Rules worth knowing:

- **`bless` is the only thing that writes `stamp:`.** No command re-stamps as a side effect — the
  moment one does, staleness stops meaning anything.
- **No `watch:` means never stale.** Staleness is opt-in per diagram.
- **A watched diagram that has never been blessed is stale**, reported as "never blessed". A new
  diagram genuinely has not been reviewed against the code yet.
- **Renames and deletions count**, not just edits — the path is part of the fingerprint.
- **Stamps are portable.** The digest uses paths relative to the source, so it is identical on every
  machine and safe to commit; a stamp blessed on macOS verifies clean on Linux CI.

### The hook

Installing the plugin registers a `PostToolUse` hook. When Claude edits a file that some diagram
watches, it says so immediately:

```
docs-manager: src/auth/service.ts is watched by docs/auth-flow.diagram.md — the diagram may now be wrong.
  review it, then: docs.sh diagram bless auth-flow
```

That is the point of the whole feature: the moment right after the code changed is the only moment
the diagram realistically gets fixed. The hook never writes anything, never blocks the edit, and
always exits 0. Projects with no `docs/` directory or no diagram sources pay a single `find` and stop.

A hook receives no command-line arguments, so if your docs live somewhere other than `docs/`, tell it
with an environment variable:

```bash
DOCS_MANAGER_ROOT=documentation
```

This is the plugin's only setting, and it exists solely because the hook cannot be passed a root the
way every command can. There is no config file.

### Optional: rendering a standalone artifact

The caption list works everywhere with no toolchain, and that is the default. If you additionally
want a rendered file — clickable nodes, print, offline — drop an **executable script** at
`docs/.docs-manager-render`:

```
.docs-manager-render  <source-path>  <out-basename>
```

Write `<out-basename>.svg` (or `.png`, `.pdf`, `.webp`, `.html`) and exit non-zero on failure.
First match in that order wins, so do not write both an `.svg` and an `.html`. Then:

```bash
docs.sh diagram render        # runs your script over every source
docs.sh diagram index --write # links any artifact it finds, per embedding doc
```

Rendering is explicit and linking is automatic, deliberately: `index` will never silently shell out
to a container on a routine run. Each embedding doc links the artifact at its own relative path.

**The plugin ships no renderer, pulls nothing and installs nothing.** Your script owns the tool, its
version pinning, and its security surface — which is also why anything language-specific (Mermaid's
`click`, D2's `link:`, theming) belongs in your script: it receives the source path and has the whole
file in front of it. The plugin never parses the fence.

If the script is absent, every command succeeds and nothing is rendered. If it fails, the failure is
reported, any previous artifact is left alone, and `index` still writes the block — rendering is
never on the critical path for a readable doc.

Working recipes for mermaid-cli, D2 and self-hosted Kroki — plus the argument contract, the failure
semantics and a setup checklist — are in
[`skills/docs-manager/references/how-to-render.md`](skills/docs-manager/references/how-to-render.md).
They are examples to adapt, not supported integrations.


## External docs

A PDF, a `.docx` or an `.xlsx` cannot be grepped and is expensive to read whole, so on its own it is
close to invisible to an agent. Each one gets a card beside it — `spec.pdf` → `spec.pdf.md` — with a
summary, `read-when:` situations, and a **Where to look** table mapping topics to pages, headings or
sheets. A later session reads the card, then opens exactly pages 31–38.

```
docs/external/
├── payments-spec.pdf          ← just dropped in: not yet filed
└── vendor-api/
    ├── payments-spec-v3.pdf
    └── payments-spec-v3.pdf.md
```

- **`docs/external/` is a convention, not a setting.** Files dropped at its top level are filed into
  a topic folder when catalogued; one found elsewhere under `docs/` is still detected.
- **`digest:` makes staleness real.** `external stamp` records the sha256 of the file's bytes once the
  card has been reviewed; replace the file and `check` reports the card as `CHANGED`.
- **A changed file names its dependants.** Under each `CHANGED` line `check` prints `REVIEW:` for
  every doc in the card's `relates-to:` and every doc linking to the card or the file.
- **docx, xlsx, pptx, odt, ods and odp are read without a runtime.** They are zip packages of XML,
  so `external outline` and `external text` use `unzip` (macOS and busybox ship it) and awk. Other formats, or no `unzip`,
  give a `none` record and the card is written from a PDF export or a description.
- **Recognised extensions:** `pdf doc docx xls xlsx ppt pptx odt ods odp rtf epub`. A `.pdf` rendered
  from a diagram source beside it is output, not reference material, and is ignored; so is `x.pdf` built from
  the markdown doc `x.md` beside it, unless it has a card.
- Files you place in the project are committed as they are; the plugin only ever writes cards.

### Remote cards

A Google Drive file or a Claude Artifact kept as reference has a **remote card** (`pricing-model.gdrive.md`,
`dashboard.artifact.md`). docs-manager lists it in `_index.md` like a local external file and checks its links; attaching,
refreshing and validating remote documents is the job of the separate **remote-docs** plugin, which works
alone or together with this one.

Card format and the cataloguing procedure: [`how-to-external-docs.md`](skills/docs-manager/references/how-to-external-docs.md).

## Onboarding a legacy project

Invoke it as `/docs-manager:docs-manager init`, or ask Claude to *onboard this legacy project*.
`survey` prints one row per source: `move` into `docs/`, `link` (it stays, e.g. the README),
`ignore`, `adopt` (already under `docs/`, no frontmatter), `write` (a doc to write from the code) and
`cite` (Makefile, compose, CI: evidence for those). Claude reviews the defaults, shows you the plan,
and runs `onboard` only on the plan you approved. A bad row rejects the whole plan before anything
moves.

What stays in place is listed in a sources block in `docs/_index.md`, so the link check guards it and
a second survey proposes nothing. Respects `.gitignore`; skips dot-folders and dependency, build and
fixture folders. Procedure and checklist: [`how-to-onboard.md`](skills/docs-manager/references/how-to-onboard.md).

## The agent instruction file (CLAUDE.md / AGENTS.md)

That file is read **in full, before every task**, which is both its value and the reason it decays:
anything learned is easiest to put where it will certainly be read. Over a few months it stops being
instructions and becomes a second, worse copy of the documentation — system descriptions, module names,
invariants — condensed until nobody can tell whether a line is still true, and duplicated from docs that
say it better.

Nothing in this tool can detect that. `index`, `links` and `check` all pass on a thousand-line instruction
file that contradicts the docs beside it.

The split the skill applies:

| | Belongs in |
|---|---|
| how to work — what to run, what never to do, when to ask, the task and git workflow | the instruction file |
| anything true about the project — how a system works, why, what a module is called, what a test guards | `docs/`, in the doc that owns the subject |

The instruction file then keeps **one pointer table**: subject → the doc that owns its rules. Docs get the
knowledge in their own voice, usually in the doc's decision record, plus a **§Code anchors** section for
the rule → module/test mapping that instruction files tend to be the only place holding.

Full method — the test, the extraction procedure, the mechanical "nothing was lost" check and a
checklist — is [`how-to-claude-md.md`](skills/docs-manager/references/how-to-claude-md.md). The skill
reads it before touching such a file, including for a single *"where does this rule go?"* decision, since
that decision repeated is how the large problem is built.

## Testing

```bash
bash scripts/test/run.sh   # every suite, under each awk this machine has (PLUG-211)
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q gawk mawk && bash scripts/test/run.sh'   # container: default, gawk, mawk, busybox awk
bash scripts/test/diagram.test.sh                                    # host
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/diagram.test.sh   # container
# same two targets for scripts/test/external.test.sh, onboard.test.sh, docs.test.sh, advice.test.sh and find.test.sh
```

Run both: the host target (macOS `bash` 3.2 + BSD userland) and the container target (bash 5 + GNU
coreutils) catch different portability bugs.

## Install

```shell
/plugin marketplace add vatvit/claude-plugins
/plugin install docs-manager@vatvit-plugins
```

When installed, invoke the tool as `bash <PLUGIN_ROOT>/scripts/docs.sh …` (the skill resolves the path).

## Upgrading

What a project needs after you update to a release. A release not listed here needs nothing beyond
updating and running `/reload-plugins` in every open session. Entries start with the releases of
2026-11-16; for earlier ones, see the git history.

### 2.3.0

- **`links` and `check` now read reference-style links** (`[label]: path`), as well as inline ones (PLUG-184).
  A dead one was never reported before, so `check` may now fail with `BROKEN LINK` on an existing doc: fix
  the definition, or remove it if nothing uses it.
- `onboard`'s `REVIEW:` lines for a path named in code now carry the line (`<file>:<line>`) and match whole
  paths only. Nothing to do.
- **A PDF built from the markdown doc beside it** (`guide.pdf` next to `guide.md`) is now output, not an
  external document (PLUG-152): `check` stops asking for its card, and the index stops listing it, so
  `index --check` reports `DRIFT` once. Run `docs.sh index --write`. A PDF that already has a card stays
  listed as before.

### 2.2.2

- **Sorting is now bytewise everywhere** (PLUG-185). If you blessed diagrams or wrote `_index.md` under a
  non-`C` locale (e.g. `uk_UA.UTF-8`), a diagram watching a folder with mixed-case or punctuated names may
  read `STALE` in `diagram check`, and an index may report `DRIFT`. Run `docs.sh diagram bless <name>` for
  those diagrams and `docs.sh index --write` once; after that the results are the same under every locale.
- **Anchor slugs drop non-ASCII symbols like GitHub** (PLUG-186): arrows, math signs, emoji, CJK and
  fullwidth punctuation. `links` stops reporting the false `BROKEN ANCHOR`s for such headings, and now
  reports a link that kept the symbol (`#rain-→-wet`), which GitHub never resolved. Fix those links.

### 2.1.0

- **`check` may print two new lines**, `advice: N findings (run: docs.sh advice)` and `excused: …`. They
  never change its exit code; a script that compares `check`'s whole output may need updating.
- **Remote cards are listed without the ☁ icon**, like a local external file; the link's
  `.gdrive.md` / `.artifact.md` name still tells them apart. A folder with remote cards reports
  `DRIFT` in `index --check` and `check` until you run `docs.sh index --write` once.

### 2.0.0

- **Remote cards moved to the remote-docs plugin.** Install remote-docs in any project that has
  `*.gdrive.md` or `*.artifact.md` cards; without it nothing validates, refreshes or stamps them. The
  card files themselves are unchanged. docs-manager still lists them in `_index.md` and checks their
  links, and its `check` only counts them (`REMOTE CARDS: N`).

## License

MIT
