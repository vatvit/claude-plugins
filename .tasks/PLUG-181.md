---
title: "docs-manager: docs.sh find — a hit as the doc, its description and the ## section to read, narrowed by the _index tree"
status: in-progress
priority: medium
tags: ["docs-manager-plugin"]
created: 2026-12-10 09:13
---

# PLUG-181

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | same area as PLUG-180 in this session; reuse list in ## Context |
| 2 | requirements | done | R1–R10; several terms = all in one section; see ## Requirements |
| 3 | assessment | — | |
| 4 | poc | — | |
| 5 | domain-lens | — | |
| 6 | architecture | — | |
| 7 | tests | — | |
| 8 | subtasks | — | |
| 9 | implementation | — | |
| 10 | tech-debt | — | |
| 11 | reflection | — | |

## Description

**Why.** Claude finds docs by grep, then reads the hit, often the whole file (found in PLUG-180,
2026-12-10). The search is cheap; the read after it is what costs. A hit that says which `##` section it is
in, and that section's lines, lets Claude read 45 lines instead of 600. Doing it by hand (`grep -n` for
headings, then a Read with an offset) is possible but rarely done.

**Using the `_index.md` tree as meant (the user, 2026-12-10).** The user expected the recursive indexes to let
Claude narrow a search to the right folder instead of walking every folder. Plain grep ignores them. `find`
can use them: a folder's card description (and its docs' descriptions) matched against the query says which
folders to search first, or which to name when the words are not in any doc's text.

**Sketch (to settle at requirements):**
- `docs.sh find <pattern> [root]`, read-only, through `docs_find` (dot-entries and git-ignored paths skipped)
  and `fm_parse`; no second walker or frontmatter reader.
- One record per hit: `path`, `line`, the doc's `description`, the enclosing heading and its line range
  (`## Retry  40–85`); several hits in one section give one record.
- Hits in descriptions (a doc's or a folder card's) are reported as such, so a query that matches only a
  folder's purpose still points somewhere.
- Output short enough to read whole; a cap with "N more" past it.

**Out of scope:** ranking beyond "description hits, then text hits"; any index file or cache; fuzzy search.

## Context

Covered by PLUG-180's context and implementation in the same session (2026-12-10); not re-explored. What this
task reuses, so nothing is written twice:
- `docs_find` (the one walk), `list_entries` (`docs.sh`: what a folder lists: docs, carded externals, remote
  cards, sub-folders with their folder card), `fm_field` (descriptions).
- `lib.sh` awk snippets: `AWK_FENCE` (a `#` inside a code fence is no heading), `AWK_CHARS` (character
  count), `AWK_FOLD` (`lc()`: lower-case Latin-1/Greek/Cyrillic the same on every awk, for a case-insensitive
  match). Passing text into awk: `ENVIRON`, not `-v` (backslashes), as `extract.sh` does.
- New module `scripts/find.sh`, sourced by `docs.sh` like `advice.sh`; tests in `scripts/test/find.test.sh`.
- Same exclusions as `index`: dot-entries, git-ignored paths, diagram sources, local copies of remote cards,
  the bytes of external files; the generated `AUTO-INDEX` block (it repeats descriptions, searched separately).
- Collisions: none; PLUG-182 (test helpers) is proposed, not started.

## Requirements

**How it searches** (the user left it to Claude, 2026-12-10, "you know how you search"): the way Claude
already searches with grep, plus the one thing grep cannot do.
- R1. `docs.sh find <term>… [--in <folder>]`: each term is an extended regular expression (`retry|повтор` for
  synonyms), matched case-insensitively, Cyrillic and Latin-1/Greek included (`AWK_FOLD`).
- R2. One term: every line it matches. **Several terms: a section is a hit only when every term matches in
  it**, on any of its lines: what grep, being line-based, cannot do, and what Claude otherwise does with two
  searches and a whole-file read.

**Where**
- R3. Text: docs, cards of external files, remote cards, and the prose of `_index.md`; frontmatter and the
  `AUTO-INDEX` block are not text. Descriptions: every folder card and every listed entry, matched apart.
- R4. Skipped as everywhere: dot-entries, git-ignored paths, diagram sources, local copies of remote cards,
  the bytes of external files.

**What it prints**
- R5. First the description matches (`folder` or doc, path, description): the `_index` tree used to narrow.
  Then the text hits grouped by doc: the doc's path and description, then one line per section,
  `<heading> (<first>–<last>) · <n> hits · <line>: <snippet>`, where first–last is the range to Read.
- R6. A section is the nearest heading above the hit, to the line before the next heading of the same or a
  higher level (sub-sections included); a hit above the first heading is `(top)`. A `#` line in a code fence
  is no heading. Several hits in one section are one line.
- R7. The snippet is the first hit line, trimmed, cut at 100 characters (never inside a UTF-8 character).
- R8. At most 30 section lines; past them one line `… N more sections in M docs — narrow the terms or use
  --in <folder>`.
- R9. Nothing found: `nothing in <root> for <terms>`, then the top-level folders with their descriptions,
  to choose other words or a folder; exit 1. Found: exit 0. Bad usage or a missing root: exit 2.
- R10. Read-only; the same walker and parsers as every other command.

## Acceptance criteria

- A hit names the doc, its description, and the enclosing heading with its line range; a hit before the
  first heading names the doc's top.
- A match in a folder card's or a doc's `description` is reported even when no text matches.
- Skips what every other command skips (dot-entries, git-ignored paths, diagram sources, cards' bytes of
  external files); the same walker and parser as the rest of the plugin.
- Non-ASCII text (Cyrillic) found and line ranges right on both targets.
- SKILL.md tells Claude to use it instead of a bare grep over the docs root, with trigger phrases kept few
  (the skill description is already long, PLUG-139).
- SKILL.md also says what to do when `find` returns nothing, or nothing that answers the question (the user,
  2026-12-10), worded so Claude does not search twice out of distrust: **`find`'s answer is final for those
  words in the docs root; never re-grep the docs root with the same words.** The next step always changes
  something: other words (a synonym, the term the code uses; `find` again), or another place (code, tasks,
  `CLAUDE.md` by grep; external files' text by `docs.sh external text`). An answer found outside the docs is a
  gap in the docs: say so, and propose adding it. No grep built into `find`, which would search the same
  files twice.
- Synonyms are Claude's job, not the script's (the user asked, 2026-12-10; no aliases for now): SKILL.md says to
  put synonyms and the other language's word into one query with `|`, to look up the project's glossary
  (a doc like any other) when unsure of the canonical term, and after an empty result to take the words from
  the descriptions `find` printed.
- Tests on host and docker, each case seen failing first; README, Upgrading if needed, release steps per the
  root CLAUDE.md.
