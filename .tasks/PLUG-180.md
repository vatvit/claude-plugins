---
title: "docs-manager: advise on oversized docs and crowded folders — size and file-count checks, configurable, with an ignore list"
status: proposed
priority: medium
tags: ["docs-manager-plugin", "quality"]
created: 2026-12-10 08:38
---

# PLUG-180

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
  sub-folder inherits them and may override; `advice: off` (name to settle) turns the advice off for the
  folder and everything under it.
- A single doc opts out in its own frontmatter, the same key.
- Why: a setting sits next to what it governs and moves with it; no list of paths to go stale on a rename;
  no new file. The cost, settings spread over the tree, is paid by `check` printing one line of what is
  excused (e.g. "advice off: 3 folders, 2 docs"), so nothing is hidden.
- Not the remote-docs `.source.md`: plugins never depend on each other. `DOCS_MANAGER_ROOT` stays an
  environment variable: the hook needs the root before it can read any card.

Still open, for the design:
- Size measure: lines, words or characters, and whether frontmatter, fences and generated blocks
  (`AUTO-INDEX`, `AUTO-DIAGRAM`) count. Count characters, not bytes, for non-ASCII text (awk traps in the
  root CLAUDE.md). Default thresholds.
- File count: docs only, or sub-folders too; whether external files and their cards count.
- Where it shows: `check` (as advice lines that do not change its exit code), and possibly a command of its own.
- Git-ignored paths and dot-entries are already skipped everywhere; the new checks follow the same rule.

## Acceptance criteria

- A doc over the size threshold and a folder over the file-count threshold are each reported with the
  measure, the limit and a recommendation; `check`'s exit code does not change because of them.
- Both thresholds are set in the folder card (`_index.md` frontmatter), inherited per key by sub-folders;
  without any, sensible defaults apply.
- A folder (with everything under it) is excused in its card, a single doc in its own frontmatter; `check`
  says how many are excused.
- Tests on both targets (host, docker), each new check seen failing first; the README, SKILL.md trigger
  phrases and release steps per the root CLAUDE.md.
