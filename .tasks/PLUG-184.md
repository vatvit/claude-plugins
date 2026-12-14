---
title: "docs-manager: docs.sh move — move/rename docs and rewrite every reference (links, project-root paths in code, agent memory)"
status: approved
type: feature
priority: medium
tags: ["docs-manager-plugin"]
created: 2026-12-11 07:33
---

# PLUG-184: docs-manager `docs.sh move`

## Why

`docs.sh advice` now tells a project to split oversized docs and group crowded folders into sub-folders, but the
plugin has no way to *do* a move safely. Moving a doc by hand breaks: relative links in every other doc (and the moved
doc's own links, written from its old folder), anchors, project-root mentions (`docs/x/y.md`) in code comments,
tests that read a doc, agent instruction files, skills, and the agent's auto-memory outside the project. A consumer
project had to write its own mover to act on the advice.

## What

`docs.sh move <old> <new> [<old> <new>]… | --plan <tsv>`:

- moves each file (`git mv` when tracked);
- rewrites relative markdown links (inline and reference definitions) in every `.md`: resolved from the file's *old*
  folder, mapped through all moves of the batch, written relative to its *new* folder; untouched links stay
  byte-for-byte;
- rewrites project-root mentions of the old paths in text files outside docs (bounded: not inside a longer name);
- optional extra dirs to rewrite (the agent's memory dir); a configurable skip list (task/history folders keep the
  path that was true when written);
- a lock so two runs cannot both rewrite one file;
- runtime-free like the rest of docs.sh (bash + awk), or a clear statement if a helper runtime is needed.

## Acceptance

- Tests: link to a moved doc keeps its anchor; untouched links unchanged; moved doc's own links re-relativised; a
  batch of docs moved together link to each other; root-path mention in code rewritten but not inside a longer
  name; skip-listed folder untouched; extra dir rewritten.
- SKILL.md: advice section points to `move` as the way to act on a split/regroup finding.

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

## Current State

Proposed.

## Assessment note (2026-12-14)

Most of the mechanics already exist in `survey.sh` for `onboard`: `move_file` (`git mv` when tracked),
`moved_to` / `moved_from` (a batch of moves, folders too), `rewrite_links` (re-relativises a moved doc's own
links and the links to it, through the one parser `md_link_dests`) and `report_mentions`. So `move` is mostly
that machinery exposed for moves inside the docs tree. It is a refactor into a shared helper, not a second copy.

What a script should **not** do silently:
- Rewriting path mentions in code and in non-markdown files: onboard deliberately **reports** them (`REVIEW:`)
  instead of editing, because substring matching is safe for a report and unsafe for an edit. Keep that default;
  a rewrite at most opt-in, bounded matches only.
- Agent memory outside the project: outside the project root, so report it; never write there by default.

Re-check this at the start of the work (`context`/`assessment`), against the code as it is then.
