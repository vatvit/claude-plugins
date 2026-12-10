---
title: "docs-manager: docs.sh find — a hit as the doc, its description and the ## section to read, narrowed by the _index tree"
status: proposed
priority: medium
tags: ["docs-manager-plugin"]
created: 2026-12-10 09:13
---

# PLUG-181

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | — | |
| 2 | requirements | — | |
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
- Tests on host and docker, each case seen failing first; README, Upgrading if needed, release steps per the
  root CLAUDE.md.
