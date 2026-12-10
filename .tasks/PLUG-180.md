---
title: "docs-manager: advise on oversized docs and crowded folders — size and file-count checks, configurable, with an ignore list"
status: in-progress
priority: medium
tags: ["docs-manager-plugin", "quality"]
created: 2026-12-10 08:38
---

# PLUG-180

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | code to touch, reuse list_docs/fm_parse/docs_find; char count needs a portable way; see ## Context |
| 2 | requirements | done | R1–R13: flat advice-* keys, inheritance, 4 metrics, docs.sh advice + check summary; see ## Requirements |
| 3 | assessment | done | ready; first refactor build_block → list_entries, extract AWK_FENCE, add card_setting; see ## Assessment |
| 4 | poc | skipped | the one unknown (char count on four awks) was settled in assessment |
| 5 | domain-lens | done | terms fixed; *folder card*, never bare *card*; see ## Domain |
| 6 | architecture | done | advice.sh + list_entries + AWK_FENCE/AWK_CHARS + folder_card_chain; see ## Architecture |
| 7 | tests | done | advice.test.sh A1–A12, written red before the code; see ## Tests |
| 8 | subtasks | skipped | one slice; the refactor is its first commit, not a task of its own |
| 9 | implementation | done | refactor 99c2fa9, advice 623cc9e; 42 tests, host/docker/gawk/mawk/no-HOME/standalone |
| 10 | tech-debt | done | PLUG-182: one helper file for the test suites |
| 11 | reflection | done | root CLAUDE.md awk trap: counting characters; docs-manager CLAUDE.md, README, SKILL updated |

## Description

**Goal (the user, 2026-12-10):** help Claude first, and people second, organise docs more granularly and
efficiently. The user: the focus is Claude; a person can find the information in other sources. A check is worth only what it makes easier to do next, so each piece of advice says what to do,
not only what is over a limit.

A docs set grows in two ways that hurt it and that nothing reports today:
- **A doc too large.** One doc holding several purposes is hard to read, link to and keep current, which
  breaks the plugin's own *one doc, one purpose* rule (SOLID *S*). Past some size it should be split into
  smaller docs, or the folder reorganised.
- **A folder with too many files.** Its `_index.md` turns into a long flat list nobody scans. Past some
  count the folder should be split into sub-folders.

Both are **recommendations, never blockers**: a report line that says what is over the limit, by how much,
and what to consider (split the doc / group the folder into sub-folders). `check` must not fail because of
them.

Wanted by the user:
- Both thresholds **configurable**.
- An **ignore list**: a single file, or a whole folder (and what is under it), is left out of either check,
  e.g. a generated reference or a folder that is long by nature (a changelog, an archive).

**Decided with the user (2026-12-10): the settings live in the folder card, not in a config file.**
- The folder card is the folder's `_index.md` frontmatter: docs-manager already reads its `title` and
  `description`, and only the `AUTO-INDEX` block is generated, so keys there are kept.
- Keys are inherited down the tree, key by key: the project's thresholds go in the root `_index.md`, a
  sub-folder inherits them and may override; `advice: off` turns the advice off for the
  folder and everything under it.
- A single doc opts out in its own frontmatter, the same key.
- Why: a setting sits next to what it governs and moves with it; no list of paths to go stale on a rename;
  no new file. The cost, settings spread over the tree, is paid by `check` printing one line of what is
  excused (e.g. "advice off: 3 folders, 2 docs"), so nothing is hidden.
- Not the remote-docs `.source.md`: plugins never depend on each other. `DOCS_MANAGER_ROOT` stays an
  environment variable: the hook needs the root before it can read any card.

**Decided with the user (2026-12-10): a combined check, several metrics, each its own threshold** (each a
key in the folder card, inherited and overridable like the rest; defaults below are proposals):
- **A doc**:
  - size in **characters**, not lines or bytes: what a reader (and Claude) pays is close to characters; a
    table can be one line, wrapped prose many. Default: see *Defaults* below. Count characters, not bytes, for
    non-ASCII text (awk traps in the root CLAUDE.md);
  - the number of `##` sections, a sign of several purposes in one doc. Default: see *Defaults* below.
- **Out of scope** (the user, 2026-12-10): checking `CLAUDE.md` / `AGENTS.md`. They live outside the docs
  root the checks walk; their size stays a matter for `how-to-claude-md.md`, applied by hand.
- **A folder**:
  - the number of **files** in it: no sub-folders, no cards (`_index.md`, an external file's card, a remote
    card); an external file and its card count once. Default: see *Defaults* below;
  - **their descriptions**: missing, `TODO`, too short to say anything, or the same in two docs of one folder.
    For Claude an index with good descriptions matters more than its length.

**Defaults (the user, 2026-12-10: "pick what is convenient for YOU, it is all for you"; not tuned to the
user's existing projects, which may already have the problem):** chosen from how Claude works with a doc,
not from any repo's numbers. Claude reads a doc whole to change one part of it, so size is paid on every edit;
it chooses which doc to open from the index line alone, so descriptions matter more than count.
- doc: **15 000 characters** of authored text (about 4k tokens of English, 5–6k of Cyrillic): one read
  that still leaves room to work; above it, a doc almost always holds more than one purpose;
- doc: **8 `##` sections**: one purpose rarely needs more;
- folder: **20 files**: an index read once and chosen from without scrolling back;
- description: **at least 4 words**, and **at most 200 characters** (one index line; a longer one is the
  doc's text leaking into the index). Missing, `TODO`, or the same text as another doc in the folder is
  always flagged.
Each is a key in the folder card, so a project with other needs overrides it.

Why several metrics: size alone is a proxy. What costs a reader is a doc with several purposes (an edit in
one place contradicts another place in the same doc) and an index whose descriptions do not say which doc
to open. When the user asked, Claude said lines barely matter to it; tokens, close to characters, do.

Measured on this repo at the time (87 docs outside `.tasks/`): median about 4 800 characters; over 20 000:
`how-to-remote-docs.md` (34k), `questionnaire.md` (31k), `docs-manager/CLAUDE.md` (24k), the root
`CLAUDE.md` (21k), `crew/CLAUDE.md` (20k).

**Decided (2026-12-10):**
- A doc's size counts **the whole file as read**: frontmatter, fences and generated blocks (`AUTO-DIAGRAM`)
  included. The metric is what a reader pays to read the doc, and Claude reads all of it; a generated
  diagram moves with the section that embeds it when the doc is split, so the advice stays actionable.
  Simplest rule, nothing to explain. (Claude decided, the user asked it to.)
- Where it shows (the user agreed): `check` prints one summary line (`advice: N docs, M folders — run
  docs.sh advice`), exit code unchanged; `docs.sh advice [root]` prints every finding with its measure,
  limit and recommendation.

Also:
- Git-ignored paths and dot-entries are already skipped everywhere; the new checks follow the same rule.

## Context

**Added by the user (2026-12-10), done alongside:** remove the ☁ icon from remote-card lines in `_index.md`.
The user never saw it, yet a user's Claude mentions it and that confuses. A remote card is now listed like a
local external file; its link (`.gdrive.md` / `.artifact.md`) still tells them apart. Tests first (4 red in
`external.test.sh`, then green), mentions removed from both plugins' docs, an Upgrading `### 2.1.0` entry in
the docs-manager README (DRIFT until `index --write`). The version bump to 2.1.0 waits for this task's release.

**Code organisation (the user, 2026-12-10):** follow best practice, SOLID and DRY. For this task that means:
the advice is its own module `scripts/advice.sh`, sourced by `docs.sh` like `diagram.sh` / `external.sh`
(one purpose per file); each metric is a small function behind one record shape
(`kind<TAB>path<TAB>measure<TAB>limit<TAB>advice`), so a new metric adds a function, not a branch in the
printer (open/closed); the card settings are read through one helper in `lib.sh` (inheritance in one place),
the tree through `docs_find`, frontmatter through `fm_parse`, a folder's files through `list_docs`; no second
copy of any of them.


**Prior tasks:** no epic. Related, not overlapping: PLUG-139 (blocked, another session's file) measures
*skill* size and found docs-manager's SKILL.md `description:` already at ~2 980 characters, over the
1 024 Agent Skills limit, so its trailing trigger phrases may be cut. Adding phrases here (acceptance
criteria) makes that worse; keep them few and note it in PLUG-139's favour, do not fix it here.
PLUG-140 (completed) gave `fm_parse` YAML-comment handling, which the card keys inherit for free.

**Docs:** `docs-manager/CLAUDE.md` (layout, `lib.sh` rules, testing) is the canonical guide; it says
`DOCS_MANAGER_ROOT` is the plugin's only setting (line ~161): that sentence changes with this task, since
card keys become settings too. README and SKILL.md need a section for the advice.

**Code to touch:**
- `docs-manager/scripts/docs.sh`: `cmd_check` (l. ~224) runs index/diagram/external/links and ORs
  their rc; the advice joins it as a step that never sets `rc`. `list_docs` (l. ~41) already gives a
  folder's docs without `_index.md`, diagram sources, cards, remote cards and remote copies: that is the
  "files, no cards" count, so reuse it rather than a second filter; an external file must then be added
  once (`list_cards` in `external.sh` gives its card). `list_subdirs` gives the folders.
- `docs-manager/scripts/lib.sh`: `fm_parse` / `fm_field` (l. ~123/184) are the only frontmatter readers,
  do not add another; `docs_find` is the only tree walk (dot-entries and git-ignored paths skipped).
  Inheritance of card keys does not exist yet: a walk root → leaf carrying the parent's values is new code;
  `cmd_index` walks deepest-first (`sort -r`), the advice walk can sort the other way.
- `cmd_index` creates a missing `_index.md` with `title` + `description: TODO` only and regenerates only the
  `AUTO-INDEX` block, so keys added to a card survive `index --write` (verify in a test).
- Character count: `wc -m` or awk `length` depend on locale; busybox/mawk count bytes (root CLAUDE.md
  awk traps). Needs a portable character count, e.g. count bytes that are not UTF-8 continuation bytes
  (`LC_ALL=C`, byte not in 0x80–0xBF).

**Tests:** `docs-manager/scripts/test/docs.test.sh` (index/links/check; `fresh`, `doc`, `check`, `has`
helpers), host + `docker … bash:5`, plus the no-HOME loop; commands in `docs-manager/CLAUDE.md` *Testing*.
A new `advice.test.sh` or a section in `docs.test.sh`.

**Parallel-session collisions:** none: no other in-progress task; crew sessions (delay, kickoff) do not
touch `docs-manager/`.

## Requirements

EARS. "Entry" = a line of the folder's `AUTO-INDEX` block other than a sub-folder: a doc, an external file
(with or without its card, counted once), a remote card. "Card" = the folder's `_index.md` frontmatter.

**Settings**
- R1. Settings are flat frontmatter keys, so they read with `fm_field` and grep as one word:
  `advice-doc-chars` (15000), `advice-doc-sections` (8), `advice-folder-files` (20), `advice-desc-words` (4),
  `advice-desc-chars` (200), and `advice` (`on` | `off`, default `on`).
- R2. The value of a key for a folder is the one in the nearest card from that folder up to the root, else the
  default. A doc uses its folder's values; a doc's own `advice:` overrides its folder's for that doc.
- R3. A threshold of `0` turns that metric off. A value that is not a non-negative integer, or an `advice`
  value other than `on`/`off`, is reported as `ADVICE SETTING: <card>: <key>: <value>` and the inherited value
  is used.
- R4. `index --write` keeps every key in a card byte for byte (only `AUTO-INDEX` is regenerated).

**Metrics** (each skipped where `advice` resolves to `off`, or its threshold is `0`)
- R5. When a doc has more characters (not bytes; the whole file, frontmatter and generated blocks included)
  than `advice-doc-chars`, report it with the count, the limit, and its `##` sections with each one's
  characters, largest first, as the split candidates.
- R6. When a doc has more `##` headings (ATX, outside code fences) than `advice-doc-sections`, report it with
  the count, the limit and the headings.
- R7. When a folder has more entries than `advice-folder-files`, report it with the count and the limit, and
  the groups of three or more entries whose file names share a first word (split at `-`, `_`, `.`), as
  candidate sub-folders; with no such group, say "group by description".
- R8. For each entry of a folder and each sub-folder's card, report a description that is missing, `TODO`,
  shorter than `advice-desc-words` words, longer than `advice-desc-chars` characters, or identical to another
  one in the same folder (both are named).
- R9. `_index.md` itself, diagram sources, cards of external files and local copies are never measured as
  docs; dot-entries and git-ignored paths are skipped, as everywhere (`docs_find`).

**Output**
- R10. `docs.sh advice [root]` prints one line per finding, `ADVICE <metric>: <path>: <measure> > <limit> —
  <recommendation>`, sorted by path then metric, then
  `excused: N folders, M docs` when any are off. It exits 0 whatever it finds; 1 only for a missing root.
- R11. `docs.sh check` prints `advice: N findings (docs.sh advice)` when there are any, and the excused line
  when any; neither changes its exit code. With no findings and nothing excused it prints nothing new, so the
  output of a clean tree is unchanged.
- R12. Characters are counted the same on BSD awk, gawk, mawk and busybox, for any UTF-8 text.

**Skill**
- R13. SKILL.md: when Claude is about to edit a doc or folder that `advice` flags, it proposes the split or
  regrouping to the user and does not do it unasked; a new doc is written under the thresholds; and the short
  "write to be found by grep" guidance (acceptance criteria). Trigger phrases: at most two new ones.

## Assessment

The codebase is ready; three things need work before the metrics, all inside docs-manager:

1. **The index entries are enumerated inline in `build_block`** (`docs.sh`): sub-folders, docs, externals with
   or without a card, remote cards, each loop printing its own line. R7/R8 need the very same list. Copying
   those loops into `advice.sh` would be a second definition of "what a folder lists" to drift. **Refactor
   first:** a `list_entries <dir>` record stream (`kind<TAB>path<TAB>name<TAB>desc-file`) that `build_block`
   prints from and the advice counts from. Guard: the existing suites (E2 byte-identical index, RC1–RC8,
   idempotence) must pass unchanged before any advice code is added.
2. **The code-fence rule is already in two awk programs** (`md_link_dests`, `md_anchors`: `/^ *(```|~~~)/`).
   R6 needs a third. Extract it once (an `AWK_FENCE` snippet, as `AWK_FM_COMMENT` / `AWK_FOLD` are shared)
   and use it in all three, rather than add a third copy.
3. **Card inheritance (R2) does not exist.** New helper in `lib.sh`: `card_setting <dir> <root> <key>` walks
   from `<dir>` up to `<root>` with `fm_field` and prints the first value found. One `fm_parse` per card per
   key is cheap at docs scale; if it is not, resolve all `advice*` keys in one pass per card. Decide at
   architecture, not before measuring.

**Character count (R12) — the one risk, settled by a POC here, so the `poc` step has nothing left:**
`LC_ALL=C awk '{ t = $0; n = gsub(/[\200-\277]/, "", t); c += length($0) - n + 1 }'` (bytes minus UTF-8
continuation bytes, newline counted) gave the right count (21 for ASCII + Cyrillic + `ü` + `☁` + an emoji) on
BSD awk (host), busybox (`bash:5`), gawk and mawk (alpine container). The same expression counts a section's
characters in the heading pass, so R5 needs no second program.

Also fine as they are: `fm_field` reads any new key (R1); `cmd_index` keeps card keys (R4 is a test only);
`docs_find` already skips dot-entries and git-ignored paths (R9); description words split on ASCII space,
which is the same in every awk.

## Domain

Terms, used verbatim in code, output and docs:
- **advice** — the feature and the command; a **finding** is one line of it; a **metric** is what a finding
  measures (`doc-chars`, `doc-sections`, `folder-files`, `desc`); a **threshold** is a metric's limit.
- **folder card** — a folder's `_index.md` frontmatter. Always *folder card*, never a bare *card*: in this
  plugin *card* already means an external file's card (`x.pdf.md`) and remote-docs' remote card.
- **entry** — a non-folder line of a folder's index (doc, external file, remote card).
- **excused** — a folder or doc whose own frontmatter says `advice: off`.

## Architecture

- **`scripts/advice.sh`** (new, sourced by `docs.sh` like `diagram.sh`): `cmd_advice [root]`, `advice_records
  <root>` (the record stream, `metric<TAB>path<TAB>text`, sorted), one function per metric
  (`advice_doc`, `advice_folder_files`, `advice_descriptions`), and `advice_summary` for `check`. A new metric
  is one function plus a call: the printer only formats records.
- **`list_entries <dir>`** (`docs.sh`, beside `list_docs`): the one definition of what a folder's index lists,
  records `kind<TAB>path<TAB>label<TAB>href<TAB>desc-file` with `-` for an empty field (`read` collapses
  empty tab fields). `build_block` prints from it; advice counts and checks from it.
- **`lib.sh`**: `AWK_FENCE` (`in_fence(line)`: 1 for a fence line or a line inside one) replaces the two
  copies in `md_link_dests` / `md_anchors`; `AWK_CHARS` (`chars(s)`: UTF-8 characters under `LC_ALL=C`);
  `folder_card_chain <dir> <root>`: `card<TAB>key<TAB>value` for every scalar of every folder card from `<dir>`
  up to `<root>`, nearest first. Generic; advice picks its keys from it. One `fm_parse` per card.
- **`doc_measure <file>`** (`advice.sh`): one awk pass: total characters, `##` count, and per `##` section its
  characters and heading, fences honoured via `AWK_FENCE` (lines in a fence count as characters, never as
  headings).
- Settings resolve in awk from the chain: first valid value per key wins, an invalid one becomes an
  `ADVICE SETTING` finding and is skipped; findings are `sort -u`, so a bad key is reported once.
- `cmd_check` calls `advice_summary` last; it prints only when there is something, and never touches `rc`.

## Tests

`scripts/test/advice.test.sh`, dual-target, fixtures under `mktemp -d`; thresholds set low in folder cards so
fixtures stay small:
- A1 an oversized doc: measure, limit, `##` sections largest first; exit 0.
- A2 Cyrillic counted in characters: a doc at exactly the limit passes, one character more is reported.
- A3 `##` count over the limit; a `## ` line inside a fence is not a heading.
- A4 a crowded folder: sub-folders and `_index.md` not counted; an external file and its card count once; a
  remote card counts; groups of 3+ by first word suggested; none → "by description".
- A5 descriptions: missing, `TODO`, too few words, too long, the same in two entries (both named); a
  sub-folder's folder card is checked in its parent.
- A6 inheritance: root folder card sets a threshold, a sub-folder inherits and another overrides it.
- A7 `advice: off` in a folder card excuses the subtree; in a doc, that doc; a doc's `advice: on` inside an
  excused folder is measured; `excused: N folders, M docs`.
- A8 a bad value is one `ADVICE SETTING` line and the inherited value applies; `0` turns a metric off.
- A9 defaults apply with no settings anywhere.
- A10 `check`: summary line with findings, exit code unchanged; a clean tree's output is unchanged.
- A11 `index --write` keeps the advice keys of a folder card.
- A12 dot-entries are skipped.
Refactor guard: the existing four suites pass unchanged after `list_entries` / `AWK_FENCE`, before any advice
code.

## Acceptance criteria

- Each metric over its threshold is reported with the measure, the limit and a recommendation: a doc's
  characters and `##` sections; a folder's file count
  (no sub-folders, no cards) and its weak descriptions. `check`'s exit code does not change because of them.
- The advice is actionable: for a large doc it names the `##` sections as candidates for docs of their own;
  for a crowded folder it suggests grouping by the docs' descriptions or names; for a weak description it
  names the doc.
- The skill tells Claude what to do with it: when it is about to edit a doc or folder the advice flags,
  propose the split or the regrouping to the user, never do it unasked; when it writes a new doc, keep it
  under the thresholds from the start.
- **How Claude really finds docs (the user asked, 2026-12-10):** by grep, then Read of the hit, whole or
  from a line; the `_index.md` tree mostly when it does not know the word to search for. So doc size and
  `##` sections weigh most (a heading is where a read can start), descriptions and folder count less.
  SKILL.md gains short guidance, no check: write a doc to be found by grep — names of files and headings
  that say what is there, the glossary's terms verbatim, one subject per `##` so a hit lands in a section
  that can be read alone.
- The thresholds are set in the folder card (`_index.md` frontmatter), inherited per key by sub-folders;
  without any, sensible defaults apply.
- A folder (with everything under it) is excused in its card, a single doc in its own frontmatter; `check`
  says how many are excused.
- Tests on both targets (host, docker), each new check seen failing first; the README, SKILL.md trigger
  phrases and release steps per the root CLAUDE.md.

## Implementation

- `99c2fa9` refactor, behaviour unchanged (every suite green before any advice code): `list_entries` is the one
  list of a folder's index entries, `build_block` prints from it; `AWK_FENCE` is the one code-fence rule
  (`md_link_dests`, `md_anchors`, `doc_measure`).
- `623cc9e` `scripts/advice.sh` (`docs.sh advice`, summary in `check`), `folder_card_chain` and `AWK_CHARS`
  in `lib.sh`; docs-manager 2.1.0 (plugin.json, marketplace, README with Upgrading, SKILL.md `## Advice` with
  two trigger phrases, CLAUDE.md, root README and trigger-word list).
- Tests: `advice.test.sh` 42 cases, written red first (24 failing); the negative checks proven by mutation
  (fence ignored, doc and folder excuses ignored, sub-folders counted, a description its own duplicate,
  `check`'s exit code changed): each turned at least one case red. One mutation turned none, which added A7f.
- Green: host (bash 3.2, BSD awk), `bash:5` (busybox), gawk and mawk as `awk`, no HOME, the plugin copied
  out alone. On this repo's `docs/`: 1.2 s, one real finding (a 217-character description, shortened).

## Reflection

- Root `CLAUDE.md`, awk portability traps: how to count characters the same on every awk.
- docs-manager `CLAUDE.md`: `advice.sh` section, `list_entries`, `AWK_FENCE`, `AWK_CHARS`,
  `folder_card_chain`; `DOCS_MANAGER_ROOT` is now the only *environment* setting.
- Memory: a scripted insert before a heading once dropped the heading; check headings after such edits.

## Current State

Completed. docs-manager 2.1.0 committed, not pushed. Follow-ups: PLUG-181 (`docs.sh find`), PLUG-182 (test
helpers). The skill description is longer still by two phrases: PLUG-139.
