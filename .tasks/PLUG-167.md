---
title: "remote-docs: .source.md for a folder of plain local files — provider git and copy, and an unknown provider fails check"
status: completed
priority: medium
tags: ["remote-docs-plugin"]
created: 2026-12-06 18:30
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | remote.sh .source.md code, how-to, tried provider: git on a temp folder (passes unvalidated) |
| 2 | requirements | done | Acceptance criteria as filed; publish stays asked in git (commit or ignore the files) |
| 3 | assessment | done | one script, no new file; docs-manager untouched (card names unchanged) |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | ORIGIN_PROVIDERS beside REMOTE_PROVIDERS; is_origin(); source_check, cmd_questions, diff |
| 7 | tests | done | OR1–OR3 red first (7 failing); 4 mutations each turned a test red |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | remote-docs 1.3.0 |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | how-to: Folders of plain files; CLAUDE.md invariant; README + Upgrading 1.3.0; triggers |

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

## Result

remote-docs 1.3.0: `provider: git` (needs `remote-url`) and `provider: copy` (`copied-from`, free text) for a
folder of plain local files; `check` fails on any other unknown provider (`BAD SETTING`) and on git without
its url (`ORIGIN INCOMPLETE`); `questions` never asks `cards-at`, `processed` or `copy-publish` there;
`diff` refuses such a folder and says to `git pull` or copy by hand. Green on the host, bash:5, bash:5 with
git, without HOME, and standalone; docs-manager suites green.

## Current State

Done 2026-12-06, committed as remote-docs 1.3.0. Unblocks PLUG-168 for git/copy libraries.
