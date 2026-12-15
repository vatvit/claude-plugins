---
title: "docs-manager: docs.sh move — move/rename docs and rewrite every reference (links, project-root paths in code, agent memory)"
status: completed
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
| 1 | context | done | survey.sh had the mover, rewriter and mention report; md_link_dests read inline links only |
| 2 | requirements | done | per Why/What; mentions and memory report-only by default (assessment note) |
| 3 | assessment | done | refactor into move.sh, no second copy; reference definitions need the one parser |
| 4 | poc | skipped | the machinery existed and was tested |
| 5 | domain-lens | skipped | no domain terms |
| 6 | architecture | done | move.sh holds the machinery; project_files and AWK_REFDEF in lib.sh; onboard calls move.sh |
| 7 | tests | done | move.test.sh 41 checks, seen red; 9 mutations red |
| 8 | subtasks | skipped | one release |
| 9 | implementation | done | docs-manager 2.3.0 |
| 10 | tech-debt | done | test helpers still copied per suite: PLUG-182 |
| 11 | reflection | done | SKILL.md Moving docs, README, plugin CLAUDE.md, Upgrading 2.3.0 |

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

## Implementation (2026-12-15, docs-manager 2.3.0)

- `docs.sh move <old> <new>… [--plan <tsv>] [--skip <dir>]… [--also <dir>]… [--rewrite-mentions]`, from the project
  root. Folders are expanded into their files; an external file takes its card along; the whole batch is checked
  before anything moves (`move_plan`); a `mkdir` lock in the git common dir (else `.docs-manager-move.lock`).
- **No second copy.** `move_file`, `moved_to`, `moved_from`, `rewrite_links` moved from `survey.sh` to a new
  `move.sh`; `project_files` to `lib.sh`. Onboard calls them.
- **Reference definitions** (`[label]: dest`) are read by `md_link_dests` through `AWK_REFDEF`, so `links` now
  checks them too (an Upgrading note: a dead one fails `check` now) and `rewrite_links` re-points them. The
  rewriter also stopped editing inside fenced code, which the parser already skipped.
- **Mentions** (a project path in code, `CLAUDE.md` prose): one bounded scanner, `AWK_MENTION`, for move and
  onboard; `REVIEW: <file>:<line> names <old>, now <new>`. Reported by default, rewritten with
  `--rewrite-mentions`. `--also` (agent memory) is report-only always. Onboard's REVIEW lines gained the line
  number and stopped matching inside longer names.
- Tests: `move.test.sh`, 41 checks (M, W, B, F, E, L, A, R, K, G), seen red (31 failing) before the code. Nine
  mutations each turned a case red (bounds before/after, refdef parse/rewrite, card follow, skip, lock,
  overwrite guard, rewrite flag). All docs-manager suites green: host, container, no HOME, git, gawk, mawk;
  move and onboard also standalone (plugin copied alone).
- Tried on a copy of this repo: `docs/guides/building.md` → `docs/guides/howto/building.md` in 4.5 s; the index
  link rewritten, a new folder index (`description: TODO`), the root CLAUDE.md mention reported; `check` clean.
- Not done: `./docs/x.md` in text is not matched as a mention (the `/` before it is a path character); a
  diagram source's `refs:`/`watch:` paths are not rewritten when the diagram moves (`check` reports them).

## Current State

Completed in docs-manager 2.3.0. Next: PLUG-187 (`docs.sh split`) builds on `move.sh`.
