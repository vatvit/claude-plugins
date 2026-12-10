---
title: "docs-manager: docs.sh find — a hit as the doc, its description and the ## section to read, narrowed by the _index tree"
status: completed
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
| 3 | assessment | done | ready; risks: a bad regex, `.` matching a byte under LC_ALL=C; see ## Assessment |
| 4 | poc | skipped | no unknown: same awk building blocks as PLUG-180, proven on four awks |
| 5 | domain-lens | done | term, hit, section, description match; see ## Architecture |
| 6 | architecture | done | find.sh; one awk pass over all files; minimal section rule; see ## Architecture |
| 7 | tests | done | find.test.sh F1–F14, red first; see ## Tests |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | find.sh, cut_chars, docs 2.2.0; 304a1c6; see ## Implementation |
| 10 | tech-debt | done | folder walk unified into docs_dirs (3 copies → 1); test helpers stay PLUG-182 |
| 11 | reflection | done | docs-manager CLAUDE.md, SKILL.md, READMEs; see ## Reflection |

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

## Assessment

Ready: every building block exists (PLUG-180). Two risks, both handled in code and tests:
- A term that is not a valid ERE makes awk abort. Each term is tried once before the search
  (`"" ~ term`); a failure is `bad term: …`, exit 2.
- Under `LC_ALL=C` (needed for `lc()` and byte-safe cuts) a `.` in a term matches one byte, not one
  character: `пр.віт` misses. Accepted and said in the skill: use `.*` or a class, as in any byte grep.

## Architecture

Terms: a **term** is one ERE argument; a **hit** is a line a term matches; a **section** is a heading with
the lines up to the next heading of the same or a higher level; a **description match** is a term set matched
in a folder card's or an entry's `description`.

- `scripts/find.sh` (new, sourced by `docs.sh`): `cmd_find` parses `<term>… [--in <folder>]`, checks each
  term, walks the folders (`docs_find`), and per folder takes `list_entries` once for both the descriptions
  and the files to search (docs, external cards, remote cards, the folder's `_index.md`). One awk pass over
  all files (`find_sections`) emits `path<TAB>first<TAB>last<TAB>heading<TAB>hits<TAB>line<TAB>snippet`; the
  shell only formats. Terms reach awk in a temp file read with `getline` (not `-v`: backslashes).
- **Which section is reported** (`find_sections`): a heading qualifies when every term hits inside its range
  and at least one hit is on its own lines (not only in a sub-section); a qualifying heading under a reported
  one is folded into it (reading the parent reads it). Lines before the first heading are `(top)`. When the
  terms meet only across the whole doc, it is `(whole doc)` with the file's range. With one term this is
  simply the innermost heading of each hit, merged upwards.
- `AWK_CHARS` gains `cut_chars(s, n)`: the first n characters, never splitting a UTF-8 sequence.

## Tests

`scripts/test/find.test.sh`, host and docker, gawk and mawk:
F1 a hit: heading, range (sub-sections included), count, snippet; F2 `(top)`; F3 two hits in one section are
one line; F4 several terms: only the section holding all; spread across the doc → `(whole doc)`; F5 a folder
card's and a doc's description matched with no text hit; F6 case-insensitive, Cyrillic both cases, right line
numbers; F7 ERE alternation; F8 skipped: frontmatter, `AUTO-INDEX`, dot-folders, diagram sources, local
copies, external bytes; external card text searched; F9 a `#` in a fence is no heading; F10 the 30-line cap
and its `… N more` line; F11 nothing: exit 1 and the root's listing; F12 bad term and missing folder: exit 2;
F13 `--in` narrows; F14 snippet cut at 100 characters without breaking a character.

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

## Implementation

- `scripts/find.sh` (new, sourced by `docs.sh`): `cmd_find`, `find_sections` (one awk pass), `find_descriptions`,
  `find_format`. `lib.sh`: `cut_chars` in `AWK_CHARS`, `docs_dirs`. docs-manager 2.2.0.
- The section rule changed once under test: "a hit on its own lines" let a parent take a pair of terms that
  met only in its sub-section (F4f, seen red). Now the innermost section holding all terms wins.
- busybox awk accepts a broken regex silently, so the term check is `grep -E` (F12 was red only in the container).
- Results: find 36 on host, docker, no HOME, gawk, mawk; all other suites unchanged and green on both targets;
  remote-docs 188; `check-descriptions.sh` ok. On this repo's `docs/`: ~1.7 s.

## Reflection

- docs-manager `CLAUDE.md`: `## scripts/find.sh` (the invariants above), `docs_dirs`, `cut_chars`.
- `SKILL.md` `## Finding things in the docs`: synonyms in the query, the answer is final for those words,
  a next search changes words or place, an answer outside the docs is a gap. Trigger phrases added; root
  `CLAUDE.md` vocabulary updated. READMEs: a `## Find` section and a bullet. No Upgrading entry: nothing to do.

## Current State

Completed. Not pushed. Follow-up: PLUG-182 (shared test helpers, now 6 suites).
