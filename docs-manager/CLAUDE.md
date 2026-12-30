# CLAUDE.md — docs-manager plugin

Guidance for working on this plugin.

## What it is

A documentation-maintenance plugin: a runtime-free shell tool (`scripts/docs.sh`) plus a skill
(`skills/docs-manager/`) that encodes the docs-as-product conventions.

## Layout

```
docs-manager/
├── .claude-plugin/plugin.json   ← plugin manifest
├── scripts/
│   ├── lib.sh                   ← shared helpers, sourced by the others
│   ├── docs.sh                  ← CLI front-end: index / links / diagram / external / check
│   ├── diagram.sh               ← diagram sources → generated blocks, staleness
│   ├── external.sh              ← external files (pdf, docx, …) and their cards
│   ├── extract.sh               ← docx/xlsx/pptx/odt/ods/odp → outline / plain text (unzip + awk)
│   ├── survey.sh                ← legacy project: survey its doc sources, onboard a plan
│   ├── move.sh                  ← move: the mover, link rewriter and mention scanner (onboard uses them too)
│   ├── split.sh                 ← split: headings of an oversized doc into parts, anchors re-pointed
│   ├── advice.sh                ← advice: oversized docs, crowded folders, weak descriptions
│   ├── verify.sh                ← verify / tiers: who confirmed a doc's current text
│   ├── find.sh                  ← find: hits as doc + section to read; terms meet in one section
│   └── test/
│       ├── *.test.sh            ← the suites (no framework, no dependencies)
│       ├── lib.sh               ← sourced by every suite: counters, check/has/count/skip, fresh/doc/card/put, tree_sum, report
│       └── fixtures/            ← built OOXML/ODF fixtures; XML sources in src/, rebuilt by build.sh
├── hooks/
│   ├── hooks.json               ← PostToolUse registration
│   └── diagram-watch-hook.sh    ← warns when an edited file is watched
├── skills/docs-manager/
│   ├── SKILL.md                 ← when-to-use + commands + conventions
│   └── references/              ← loaded on demand, only for the job each one covers
│       ├── how-to-erd.md
│       ├── how-to-claude-md.md
│       ├── how-to-render.md
│       ├── how-to-external-docs.md
│       └── how-to-onboard.md
├── README.md
└── CLAUDE.md                    ← this file
```

**`lib.sh` is this plugin's, not the repo's.** Plugins must work standalone and in any
combination, so nothing here may source another plugin's file and nothing here may be shared
across plugins. DRY applies *within* a plugin — two plugins each carrying a small helper is
correct, not debt.

## scripts/lib.sh

Sourced, never executed. Holds what more than one script in *this* plugin needs:

- `fm_parse <file>` — one awk pass over frontmatter, emitting tab-separated typed records
  (`scalar|list|map<TAB>key<TAB>…`) in author order. `fm_field`, `fm_list` and `fm_map` are thin
  wrappers over it — **do not add a second frontmatter reader.** YAML comments are honoured: a
  ` # …` outside quotes is cut from every value and a comment line never ends a block list, through
  `AWK_FM_COMMENT`, which `fm_set` shares so a rewritten value keeps its comment (PLUG-140). Before it,
  `exclude: [a, b]   # note` parsed as a scalar and excluded nothing. Both run under `LC_ALL=C`: the
  walk is byte-wise, and macOS awk aborts on a regex against half a multibyte character.
- `docs_find <root> <maxdepth|""> <tests…>` — **every walk of the docs tree goes through it**, so
  all commands skip the same things: any dot-entry at any depth (`.git/` when `docs/` is its own
  repository, `.obsidian/`, a hidden file), pruned with what is under it; the root itself is never
  pruned. Anything git ignores is dropped too (`drop_git_ignored`: one `git check-ignore --stdin` per
  walk; a no-op outside git, when git is missing, or when the root itself is ignored; tracked files
  stay). Do not add a bare `find` over the docs tree. The one exception is `diagram.sh`'s walk of a
  ref's *target* folder, which is usually code and feeds stored digests (PLUG-079).
- `csort [args]` — `LC_ALL=C sort`. **Every sort in this plugin goes through it**, never a bare `sort`: its order
  reaches committed values (a diagram stamp, an `_index.md` listing), and a bare `sort` follows the user's
  `LC_COLLATE`, so a tree written under `C` read STALE / DRIFT under `uk_UA.UTF-8` (PLUG-185, case 19L; musl
  collates bytewise, so the case skips in the container and the host run is the one that can go red).
- `docs_dirs <root> [-r]` — the root and every folder under it, sorted (`-r`: deepest-first). `index`,
  `advice` and `find` walk folders through it.
- `normalize_path`, `block_rewrite`, `has_marker`, `write_if_changed`.
- `AWK_FENCE` — awk `in_fence(line)`, **the one code-fence rule**: `md_link_dests`, `md_anchors` and
  `doc_measure` all use it. Call it once per line, in order; it keeps state. `AWK_CHARS` — awk `chars(s)`,
  UTF-8 characters under `LC_ALL=C` (bytes minus continuation bytes): the same count on BSD awk, gawk, mawk
  and busybox, where `length` is bytes on some and characters on others (PLUG-180). `cut_chars(s, n)` cuts
  at a character boundary (PLUG-181).
- `folder_card_chain <dir> <root>` — every scalar of every folder card (`_index.md` frontmatter) from `<dir>`
  up to `<root>`, nearest first. How a folder-card key inherits: the first value a caller accepts wins.
- `relpath <from-dir> <to-path>` — lexical relative path. Exists because a ref is written relative
  to the source but must link correctly from every doc that embeds it, at any depth.
- `parse_ref <value>` — splits `scheme:path "optional label"` into three tab-separated fields.
- `fm_set <file> <key> <value>` — set one frontmatter scalar, preserving every other byte. Writes
  via temp file + `mv`; never `sed -i`.
- `doc_links <root>` — `file<TAB>link<TAB>target` for every relative markdown link, paths
  normalized. **The only markdown link parser** — `links` checks targets exist, `external related`
  matches targets against a card; do not grep for `](` anywhere else. Destinations come from
  `md_link_dests` (skips fenced code; CommonMark: `<…>`, balanced parens, `"title"` dropped) and `%XX` is decoded by
  `url_decode` in the shell — awk's `%c` is multibyte-unsafe under gawk. It was a
  `\]\([^)]+\)` regex, which failed every name containing `(` or an escaped space.
- `AWK_REFDEF` — awk `refdef_dest(line)`: the destination of a link reference definition (`[label]: dest`),
  with `RD_AT`/`RD_LEN` for the span a rewriter replaces. `md_link_dests` emits these too, so `links` checks
  them and `move` re-points them (PLUG-184). Prose like `[TODO]: fix this` is not one: what follows the
  destination must be a title or nothing, and a footnote `[^1]:` never is.
- `AWK_ATX` — awk `atx(line)`: an ATX heading's level, text in `ATX_TEXT`. **The one heading rule**:
  `md_anchors` slugs what it accepts and `split` cuts at it, so they cannot disagree about what a heading is.
  `md_anchors <file> n` prefixes each anchor with its line, which `split` joins on (PLUG-187).
- `project_files` — **the one project walk** (`survey`, `onboard`, `move`): `git ls-files` (so `.gitignore`
  holds) or `find`, dot-components and dependency/build/fixture folders dropped, `csort`ed so a plan lists
  identically on every machine. It is not `docs_find`, which walks the docs tree.
- `doc_link_records <root>` — the one link stream, with line and `#fragment`; `doc_links` is its
  path-only view. `md_anchors <file>` lists the anchors a link into a file may name (`s:<slug>` per ATX
  heading, GitHub rules, repeats `-1`/`-2`; `i:<id>` per `id=`/`name=` on any tag; code fences ignored).
  `links` compares them in `anchor_check` (`BROKEN ANCHOR: file:line -> link#frag`). Both awk programs
  run under `LC_ALL=C` with `AWK_FOLD`'s `lc()`, because `tolower` lower-cases `Ü` on BSD awk and gawk
  but not on busybox. A non-ASCII character is decoded to its code point and dropped when it is in
  the table of symbol/punctuation ranges in `md_anchors`, as github-slugger does (PLUG-186, A4s). Limits: no
  setext headings; a symbol outside the table is kept; case of letters beyond Latin-1/Greek/Cyrillic is not folded.
- `md_dest <path>` — **every link this plugin writes goes through it.** Wraps in `<…>` only when the
  name has a space or parenthesis, so ordinary names stay byte-identical (no DRIFT on upgrade) and
  odd ones render as links on GitHub/GitLab.
- **Never `exit` early in awk that reads a pipe under `pipefail`** — the writer can take SIGPIPE
  and the caller dies with rc 141, intermittently. `fm_field` did this until the container suite
  caught it; read to the end and keep the first match instead.

A map is never held in bash: awk emits records, the shell reads them with
`while IFS=$'\t' read -r`. That is what keeps this working on bash 3.2, which has no
associative arrays.

## scripts/docs.sh

Subcommands: `index [--write|--check]`, `links`, `diagram …`, `external …`, `check`, `advice`, `verify`, `tiers`, `find`,
`survey [project]`, `onboard <plan> [project]`, `move …`. Default root `docs`.

Key behaviors (don't regress these):
- **Deepest-first** directory processing so a parent `_index.md` reads freshly-written child
  descriptions in a single pass.
- **Idempotent** — re-running `index --write` produces no further changes.
- Only the content between the `AUTO-INDEX:START` / `AUTO-INDEX:END` markers is regenerated; prose
  outside the markers is preserved.
- The generated block is passed to `awk` via a **temp file read with `getline`**, never `awk -v`
  (which cannot carry newlines — doing so reintroduces the "newline in string" bug).
- No GNU-only flags — must work with macOS/BSD `find`/`grep`/`sed` and bash 3.2.
- **`list_entries <dir>` is the one definition of what a folder's index lists** (sub-folders, docs,
  external files with or without a card, remote cards; `-` for an empty field). `build_block` prints from
  it and `advice` counts from it; never enumerate a folder's entries a second way.

## scripts/advice.sh

`advice [root]` and the summary in `check` (PLUG-180). Sourced by `docs.sh`.

- **Advice never fails.** `cmd_advice` exits 0 whatever it finds; `advice_summary` prints only when there
  is a finding or an excuse, so a clean tree's `check` output is byte-identical to before (A10).
- **One function per metric, one record shape** (`<path>\t<metric>\t<line>`); `advice_lines` sorts and
  dedupes. A new metric is a function and a call, never a branch in the printer.
- **Settings are folder-card keys** (`ADVICE_DEFAULTS` lists them with defaults), resolved by
  `advice_settings` from `folder_card_chain`; a value it rejects is an `ADVICE SETTING` finding, reported once
  thanks to the dedupe, and the inherited value applies.
- **Size is the whole file in characters** (`doc_measure`, `AWK_CHARS`): what a reader pays to read it.
- A file with no card is skipped by the description check: `external check` already reports it.

## scripts/verify.sh

`verify <doc>… --by <actor>`, `tiers [root]`, and the `verify` metric of `advice` (PLUG-214). Sourced by `docs.sh`.

- **`verify` is the only writer of `verified:`**, as `bless` is of `stamp:`, and it needs an actor. It appends; an old
  event is history and stays. Every other byte of the doc is kept, its mode and a missing final newline too (V7c, V7d).
- **The digest decides, the dates only take away.** An event counts when its digest is the doc's; by date alone, an
  edit that forgot `generated.at` would keep a false confirmation. One without a digest goes by the dates.
- **`doc_digest` leaves out exactly what a command rewrites**: it blanks link targets through `md_link_dests` and
  `apply_link_map`, the pair `move` uses. A new command that rewrites docs mechanically has to be left out here too, or
  it voids every confirmation. Changing what is left out changes every digest: each confirmation then reads as lapsed.
- **A tier is derived, never stored**, and not shown in `_index.md`: a confirmation would then change the index.
- **`doc_events` reads the events from `fm_parse`'s records**, whichever way YAML wrote them; it is not a second reader.
  `verify_append` refuses a form it cannot extend rather than rewriting it (V7f).
- **No fields, no change**: such a doc is `none` inside, and `check`, `advice` and `find` print what they did before (V1).

## scripts/find.sh

`find <term>… [--in <folder>]` (PLUG-181). Sourced by `docs.sh`. Read-only.

- **What is searched is what is listed**: the folders from `docs_find` and, per folder, `list_entries` plus
  its `_index.md`. No second walk and no second idea of what a doc is.
- **One awk pass over every file** (`find_sections`) emits `path, first, last, label, hits, line, snippet`;
  the shell only formats (`find_format`). Terms reach awk in a temp file, never `-v` (backslashes).
- **The innermost section wins**: a heading is reported when all terms hit in its range, unless a
  sub-section holds them all and its own lines do not (F4f). Frontmatter and AUTO-INDEX are not text.
- **A term is checked with `grep -E`, not awk**: busybox awk takes a broken regex silently and matches it
  literally (F12, found in the container).
- Under `LC_ALL=C` a `.` is one byte; the skill says so instead of the code pretending otherwise.

## scripts/diagram.sh

A diagram source is `<name>.diagram.md`: frontmatter plus **exactly one** fenced block. A doc opts
in with `<!-- DIAGRAM:<name>.diagram.md -->`, which is the single declaration of the link and
carries position with it.

Key behaviors (don't regress these):
- **The fence is copied verbatim and never parsed.** The language tag is the author's choice and
  changes nothing. Rendering is the viewer's job — this plugin has no renderer and no dependency,
  and must never acquire one.
- Zero fences, two fences, or a missing language tag is an error naming the file.
- A marker pointing at a missing source reports and leaves any existing block **untouched**.
- `list_docs` excludes `*.diagram.md` — sources are input to a generated block, not documents.

### Refs

`refs:` in a source's frontmatter becomes a `**References**` caption below the fence.

- **Paths are source-relative and the href is computed per embedding doc.** Never store a resolved
  href: one source may be embedded at several depths, and case 7 in the suite exists to prove they
  differ. This is why `relpath` exists.
- **`url:` is emitted and never resolved.** No command in this plugin makes a network call, ever.
- All other schemes resolve identically today — the scheme states intent and is where PLUG-005 will
  key click injection. Do not add resolution logic that varies by scheme without a reason to.
- A source with no `refs:` emits **no** caption line, not an empty one.
- `cmd_links` checks refs at their point of declaration; the markdown pass separately validates the
  caption links in each embedding doc, so a break is caught twice.

### Staleness

- **`bless` is the only writer of `stamp:`.** If any other command ever re-stamps as a side effect,
  staleness stops meaning anything. This is the invariant the whole feature rests on.
- **Stale is a property of the source, not the embed.** Computed once per source; the notice is
  repeated into each embedding doc, never recomputed per doc.
- **The fingerprint uses paths RELATIVE TO THE SOURCE.** Absolute paths would bake the checkout
  location into a committed stamp, so every contributor would compute a different value and every
  diagram would read as permanently stale. Case 19 exists to catch a regression here; it was a real
  bug found by blessing on the host and checking in the container.
- **`has_watch` ≠ "watch matches files".** No `watch:` key means never stale (R16); `watch:` present
  but matching zero files means everything it depicted was deleted, which must still be flagged.
  Case 14b covers it.
- Renames and deletions both change the digest, by design.

### The hook

`hooks/diagram-watch-hook.sh` is the only thing this plugin runs automatically, in someone else's
project, on every edit. Non-negotiable:

- **Always `exit 0`.** Never block the tool call — no diagrams, no docs dir, malformed payload,
  unreadable file, all exit 0.
- **Never write.** It reports; blessing stays a human act.
- **Cheap when idle.** No `docs/`, or no `*.diagram.md` under it → return after one `find`.
- Do **not** wrap its body in `2>/dev/null` — the warning it exists to emit goes to stderr.
- `DOCS_MANAGER_ROOT` (default `docs`) is the **only** environment setting this plugin has, and it exists
  purely because a hook receives no arguments; the other settings are advice keys in folder cards, next to
  what they govern (PLUG-180). Do not grow either into a config file: every path in the diagram
  format is source-relative precisely so that none is needed.

### The render port

`<root>/.docs-manager-render <source> <out-basename>` — an executable the **project** supplies. The
plugin ships no renderer, pulls nothing, installs nothing.

- **Convention, not config.** This was originally specced as a `diagrams.render` config key with a
  placeholder grammar; that was dropped because it reintroduced the config file the rest of the
  format exists to avoid. Do not re-add one.
- **The script gets the source path**, so everything language-specific — Mermaid `click`, D2 `link:`,
  theming — lives there. Nothing here may learn a diagram language; that is what keeps R2/R4 true.
- **`render` is explicit, linking is automatic.** `index` must never shell out to someone's container
  on a routine run. It only links an artifact that already exists next to the source.
- Absent script → success, silent. Non-executable → reported, non-zero (a silent skip is
  undebuggable). Failing script → reported, prior artifact untouched, `index` still writes the block.
- **`ARTIFACT_EXTS` is ordered and the order is a contract.** `artifact_for` returns the *first*
  match, so a source with both `x.svg` and `x.html` links the SVG. `html` was appended last (PLUG-012)
  precisely so adding it could not change which artifact an existing project links — never reorder
  this list to express a preference, and never prepend. Case 30 pins it.
- **Script exits 0 having written nothing recognised → `NO ARTIFACT:` on stderr, rc unchanged.**
  It was printing `RENDERED:` with an empty path, which read as success while `index` linked nothing
  — the exact failure mode that made "why is my .html not showing up?" hard to answer. It is a
  warning and not a failure because a script may legitimately skip a source; case 31 pins both halves.
- **`set -e` trap:** a helper whose last command is a failing test (`[ -f … ]`) propagates non-zero
  out through `x="$(helper)"` and kills the run. `render_script` and `artifact_for` both end in an
  explicit `return 0` for this reason — "absent" is the normal case, not an error. This bit once.

## scripts/external.sh

An external file is one with an extension in `EXTERNAL_EXTS`; its card is `<file>.md` beside it.
Sourced by `docs.sh`, like `diagram.sh`.

Key behaviors (don't regress these):
- **Convention, not config.** `<root>/external/` and `EXTERNAL_EXTS` are fixed, for the same reason
  the render port is a convention — see `DOCS_MANAGER_ROOT` above. PLUG-016 originally specced a
  `.docs-manager.json` with an `externalDir` key; it was dropped against that rule. Do not re-add it.
- **The file name is the link.** A card has no `source:` key; `is_card` and `external_source` derive
  one from the other. A second place recording the pairing is a second thing to drift.
- **`stamp` is the only writer of `digest:`**, exactly as `bless` is for `stamp:`, and it is
  diff-guarded. The digest is sha256 of the file's **bytes** — never a path (case S3).
- **The `### External documents` section is emitted only when a folder has externals**, so every
  existing `_index.md` regenerates byte-identical on upgrade. Case E2 pins it.
- **A diagram's render artifact is not external.** `x.pdf` beside `x.diagram.md` is skipped (E3) —
  without that every project rendering to PDF would fail `check`. Nor is a PDF built from a doc: `x.pdf`
  beside `x.md` (E3g–E3i, PLUG-152), unless it has a card, which says someone catalogued it (E3j). PDF only: a `.docx` beside a same-named `.md` is still reference material.
- **`status` writes `-` for an empty field.** Tab is whitespace to `read`, so consecutive tabs
  collapse and shift every field after them — an orphan's card path landed in the wrong variable
  until this was fixed.
- **Placement never fails `check`.** `outside` and `unfiled` are reported by `status` only; a carded
  file kept beside the doc that uses it is a choice.
- **`move` reports broken links, never rewrites them.**
- **A dependant is `relates-to:` or a link, never `_index.md`.** `external related` reads the card's
  `relates-to:` (card-relative) plus `doc_links`, deduplicated. The generated index links every
  card, so counting it would put a `REVIEW:` line under every change. `check` parses the tree's links
  once however many files changed. A missing `relates-to:` target is reported by `links` as
  `BROKEN REF`, not by `related` — one place per breakage.

### Remote cards: listed here, managed by remote-docs (PLUG-144)

A remote card (`<name>.<provider>.md`: Drive `gdrive`, Claude Artifact `artifact`) and its local copy
(`<name>.<provider>.local.md`) belong to the **remote-docs** plugin, which attaches, stamps, diffs and
validates them. docs-manager keeps only the **name classifier** (`REMOTE_PROVIDERS`, `remote_provider`,
`is_remote_card`, `is_remote_copy`, `list_remote_cards`), so that:

- `index` lists a card under *External documents*, after local files and like them, no icon (PLUG-180); a folder with neither still
  regenerates byte-identical (E2);
- `list_docs` skips cards and copies, and a card never reaches the orphan loop;
- `links` checks a card's `relates-to:`;
- `check` prints `REMOTE CARDS: N (validated by the remote-docs plugin)` and never fails on one.

**The names are a contract shared with remote-docs** (data, never code): `REMOTE_PROVIDERS` exists in both
plugins and each suite's CT1 pins it. A new provider changes both. The old `external remote…` subcommands
exit 2 naming their `remote.sh` replacement (MV1).

## scripts/extract.sh

`external outline|text <file>`: docx, xlsx, pptx (OOXML) and odt, ods, odp (OpenDocument) are zip
packages of XML, read by `unzip -p` + awk with `RS = "<"` (one tag per record). Sourced by `docs.sh`.

- **`extract_kind` is the one capability check.** Everything unreadable — pdf (read natively),
  legacy binary, other formats, no `unzip`, a package that will not open — is a `none<TAB>reason`
  record and exit 0. A missing *file* is the only error.
- **"Empty" is the portable missing-member test.** Info-ZIP exits 11 on a missing member, busybox
  exits 0 silently; `ooxml_part` swallows both.
- **Two parts, one awk pass, joined by a sentinel record** (`<@@DOC@@>`). `FNR==NR` breaks when the
  first input is empty, and `styles.xml` / `sharedStrings.xml` are optional.
- **xlsx sheets come in workbook order** via `workbook.xml.rels`, never by file name; element names
  compare without their namespace prefix (`x:row` exists in the wild). Sheet names reach awk through
  `ENVIRON`, not `-v`, which would interpret backslashes. pptx slides come in show order the same
  way (`ooxml_order`, one helper for both).
- **One emitter per output shape.** `para_emit` (docx, odt), `slide_emit` (pptx, odp) and `letters`
  live in `AWK_XML`; the ODF readers share `AWK_ODF` (skip comments/footnotes/speaker notes, `text:s`
  spaces). A new format reuses them rather than printing its own records.
- **ods counts repeats, it never expands empty ones.** LibreOffice pads a sheet to 1024 columns and
  ~1M rows with `number-*-repeated`; the range ends at the last cell that holds something.
- Nothing here writes. Callers keeping output put it in a temp dir, never the repo.

## scripts/split.sh

`split --outline <doc>` and `split <doc> --plan <tsv> […]` (PLUG-187). Sourced by `docs.sh`; needs `move.sh`.

- **Mechanics here, judgement in the plan.** Which headings, part names, descriptions and the folder card's
  description come from Claude; the script never guesses one (no `TODO`; a missing one refuses the run, R2).
- **A line belongs to the innermost planned heading around it**, else to the hub (`split_cut`). A nested plan
  row is its own part and leaves a pointer in its parent (S4); the hub gets one `PARTS` block, and a second
  split adds to it rather than writing another (T2).
- **New anchors are computed, never derived.** Each output is slugged by `md_anchors … n` and joined to the old
  anchors through the line each output line came from (`prov`), so a de-dup suffix that changes in the hub is
  followed too (S10: `#example-1` → `#example`).
- **Links are rewritten only through `apply_link_map`** (move.sh), the one link writer; `split_relink` builds
  each file's map, resolving relative links from where the text was written (the doc, for the hub and the
  parts). Generated pointers are written doc-relative for the same reason, then re-relativised (S4, S6).
- **The awk emits typed records** (`E` problem, `R` row) instead of writing to `/dev/stderr`.
- `--dry-run` takes no lock and writes nothing (D1); a missing folder description is said but not fatal there (D3).

## scripts/survey.sh

`survey [project]` prints a plan (`action kind source destination bytes`, tab-separated);
`onboard <plan> [project]` applies one. Both `cd` into the project, so every path is
project-relative. Sourced by `docs.sh`.

Key behaviors (don't regress these):
- **`survey` writes nothing.** Not a plan file, not a temp file in the project (S2 compares the tree).
- **`onboard` checks the whole plan before touching anything** (`plan_check`); one bad row and the
  tree stays as it was (P4). An unknown action is an error, never a guess.
- **Handled = under `docs/` with frontmatter, or linked from a doc under `docs/`.** There is no other
  record. `link` and `ignore` rows become links in the sources block of `docs/_index.md` (its own
  markers, beside AUTO-INDEX), which is what makes a second survey propose nothing (A2). The block
  only grows; a stale row is a `BROKEN LINK`, reported by `links`.
- **`write`/`cite` rows only before the first onboard** (no sources block yet), or a user who dropped
  one would see it again forever.
- **Moving, link rewriting and mention reports are `move.sh`'s** (below); onboard calls them.
- **What onboard cannot rewrite, it reports.** `REVIEW:` names an `.rst`/`.adoc` moved into `docs/`,
  which has no frontmatter and no listing (N3). It also names a non-markdown text file whose text
  mentions a moved file's old path, by the same bounded scanner as `move` (N5). A `.txt` doc moves as
  `.md` instead (N1).

## scripts/move.sh

`move <old> <new>… [--plan <tsv>] [--skip <dir>]… [--also <dir>]… [--rewrite-mentions]` (PLUG-184), and the
machinery `onboard` shares. Sourced by `docs.sh`; runs in the project root.

- **One mover, one rewriter, one scanner.** `move_file` (`git mv` when tracked, so history follows, G1/G2;
  a plain `mv` removes the folders it emptied, as `git mv` does), `rewrite_links`, `report_mentions` /
  `rewrite_mentions`. Do not grow a second copy in `survey.sh` or anywhere else.
- **Link rewriting reads destinations from `md_link_dests`**, the one parser, and replaces only those:
  inside `](…)`, or a reference definition's destination span. Fenced code is left alone. A link that was
  already dead is left as written, so the report names it (O12, M5).
- **`moved_to` resolves folders too.** A link to a moved folder goes to the folder most of its files
  went to (a doc folder splits: prose to `docs/`, office files to `docs/external/`). A tie leaves the
  link alone (N4). A folder argument is expanded into its files, so that holds for `move` too (F2).
- **A mention is bounded** (`AWK_MENTION`): no path character just before, and none just after except a
  sentence's `.`, so `mydocs/a.md`, `docs/a.mdx` and `docs/a.md.bak` are not `docs/a.md` (M9, W3). All pairs
  match against the original line at once, longest first, so `a -> b, b -> c` in one batch cannot chain.
  **Reported by default, rewritten only with `--rewrite-mentions`**: a report can afford a false hit, an
  edit cannot. `--also` folders (outside the project) are only ever reported (A2).
- **The batch is checked before anything moves** (`move_plan`): every problem is printed, then nothing
  happens (R1–R4, R9). An external file takes its card along unless the batch moves the card (E1).
- **A lock** (`mkdir`, in the git common dir, else `.docs-manager-move.lock` in the project) keeps two runs
  from rewriting one file; a held lock refuses the run (R8), and the trap always releases it (R10).

## skills/docs-manager/references/

Long-form guidance that is only worth context when a specific job comes up. `SKILL.md` points at a
reference and **states no rules of its own about it** — a summary good enough to act on is a second
source of truth, and it is the copy that gets acted on, so it is the copy that drifts.

- `how-to-erd.md` — how to draw an entity-relationship diagram. It exists because **no command here
  can check an ERD**: a picture that invents a column, empties a box or draws an unjoinable edge
  passes `diagram index --check`, `links` and `check` while lying to the reader. The rules are
  scar tissue; do not trim one without knowing which picture taught it.
- `how-to-claude-md.md` — how to keep a project's agent instruction file (`CLAUDE.md`, `AGENTS.md`)
  to instructions, by moving project knowledge into the docs this plugin maintains. It exists for the
  same reason as the ERD how-to: **no command here can see the problem** — an instruction file that
  has become a duplicate, drifting copy of the docs passes every check. Keep the residue-check command
  in rule 6 runnable as written; it is what makes "nothing was lost" evidence rather than a claim.

- `how-to-render.md` — how to supply the optional `.docs-manager-render` script: the argument
  contract, the failure semantics, recipes for mermaid-cli, D2 and Kroki, and a setup checklist.
  It exists because the render port was **knowledge with no route to it** — the recipes sat in
  `README.md`, which an agent working in a consuming project never reads, so a session that hit
  "needs a `.docs-manager-render` and there is none" had nothing to suggest. The recipes now live
  here only; `README.md` links to this file rather than repeating them.

- `how-to-external-docs.md` — the card format, the `docs/external/` layout and the cataloguing
  procedure. It exists because **a card's value is in what no command can check**: whether the
  `## Where to look` rows point at the right pages. `check` proves a card exists and is current, not
  that it is true.

- `how-to-onboard.md` — the plan format and the procedure for onboarding a legacy project. It exists
  because the script only moves and links: **what to move, what a source really is, and writing the
  missing docs from the code without inventing a fact** are judgement no command can check.

Adding a reference means: the file, a pointer from `SKILL.md`, trigger phrases in the skill
`description:` (or it is unreachable), and a row here.

## Testing

```bash
bash scripts/test/run.sh   # every suite, under each awk this machine has (PLUG-211)
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q gawk mawk && bash scripts/test/run.sh'   # container: default, gawk, mawk, busybox awk
bash scripts/test/diagram.test.sh                                             # host
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/diagram.test.sh   # container
bash scripts/test/external.test.sh                                            # host (also index/check: dot-folders)
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/external.test.sh  # container
bash scripts/test/onboard.test.sh                                             # host (git cases too)
bash scripts/test/move.test.sh                                                # host (git case too; gawk and mawk too)
bash scripts/test/split.test.sh                                               # host (gawk and mawk too)
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/onboard.test.sh   # container
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/move.test.sh      # container
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/split.test.sh     # container
bash scripts/test/docs.test.sh                                                # host (git-ignore + #anchor checks)
bash scripts/test/advice.test.sh                                              # host (advice; also run it with gawk and mawk as awk)
bash scripts/test/find.test.sh                                                # host (find; gawk and mawk too, and in the container)
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/advice.test.sh    # container
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/docs.test.sh      # container
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q git && git config --global --add safe.directory "*" && bash scripts/test/docs.test.sh'   # container, git cases included
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'for t in scripts/test/*.test.sh; do env -u HOME bash "$t" | tail -1; done'   # container, no HOME
```

**No HOME.** The plugin reads nothing from HOME; the project folder is enough (root `CLAUDE.md`, *Without HOME*;
PLUG-123). The last line above keeps that true. Run it after any change that touches paths.

`bash:5` has no git, so `docs.test.sh`, `onboard.test.sh` and `move.test.sh` report its git cases (history kept, `.gitignore`
respected) as **skipped** there; the host run covers them.

**Run both, always.** The host target (macOS bash 3.2 + BSD userland) catches `declare -A`,
`globstar` and GNU-only flags; the container target (bash 5 + GNU coreutils) catches BSD-only
constructs. Either alone passes green while the other target is broken.

**A suite sources `scripts/test/lib.sh` and ends with `report <suite>`; it never defines its own assertions or
fixture writers** (PLUG-182 removed eight copies that had drifted apart). A helper only one suite needs stays in it.
`doc` writes a blank line after the frontmatter, so a doc's first body line is line 6.

The suite builds throwaway fixtures under `mktemp -d` and never touches the real repo. The
exception is the OOXML files in `scripts/test/fixtures/`: busybox has `unzip` but no `zip`, so
they are built once from `fixtures/src/` by `fixtures/build.sh` and committed — edit the XML, rerun
it, commit both. It covers
the pre-existing `index`/`links` behaviour as well as diagrams — those cases are the guard that
made the `lib.sh` extraction safe, so keep them.

To prove plugin independence, copy the directory out on its own and run the suite there — it must
pass with no sibling plugin and no repo root present.
