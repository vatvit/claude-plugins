---
title: "remote-docs: .source.md for a folder of plain local files — provider git and copy, and an unknown provider fails check"
status: proposed
priority: medium
tags: ["remote-docs-plugin"]
created: 2026-12-06 18:30
---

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

A folder's `.source.md` already says where its material comes from and how to treat it: `provider`,
`remote-url`, `purpose`, `writes`, `scope`. Other plugins want to read the same card for folders whose
files are **plain local files** fetched some other way: a process library cloned from git, or copied by
hand. One card format then serves remote-docs, docs-manager and the reader (process-lifecycle reads the
keys as data; no code is shared).

Found while designing process libraries (vision, point 6, in `docs/process/vision.md`). Tried on a temp
folder with remote-docs 1.2.0: `.source.md` with `provider: git` passes `remote.sh check` (OK) and
`purposes` reads its settings. So it is tolerated, not supported:
- **An unknown provider is never reported.** A typo (`gdirve`) passes `check` the same way.
- **The meaning is undocumented.** The how-to describes `.source.md` as the origin of *cards*; a folder of
  plain files with no cards, whose files are fetched by git or by hand, is not described.
- **`questions` asks `cards-at`**, which does not apply to such a folder.

## Acceptance criteria

- `provider: git` (with `remote-url`, optionally `ref`) and `provider: copy` (with `copied-from`, free
  text) are documented: a folder of plain local files with no cards, refreshed by `git pull` or by hand,
  read through its `purpose` / `writes` / `scope` like any attached folder.
- `check` fails on a provider that is not in its list, naming the value.
- `questions` asks only what applies to the provider (no `cards-at` for git/copy).
- `diff`, `stamp`, `guard` refuse or skip git/copy folders with a clear message, never treat them as Drive.
- docs-manager's contract tests (CT1) still pin the provider names it knows; a git/copy folder lists its
  plain `.md` files as docs, as today.

## Depends on

Nothing. The process-lifecycle side that reads these folders is separate.

## Current State

Filed 2026-12-06. Not started.
