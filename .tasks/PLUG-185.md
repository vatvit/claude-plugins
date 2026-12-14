---
title: "docs-manager: diagram fingerprint sorts by locale — the same tree is fresh under C and stale under uk_UA"
status: completed-progress
type: bugfix
priority: high
tags: ["docs-manager-plugin"]
created: 2026-12-11 08:04
---

# PLUG-185: diagram fingerprint must sort bytewise

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | diagram.sh fingerprint + every listing sort; locale uk_UA.UTF-8 on the host reorders a/B |
| 2 | requirements | skipped | the task's What |
| 3 | assessment | done | 18 bare sorts in 6 scripts, index listings too, not only the stamp |
| 4 | poc | skipped | small |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | one csort helper in lib.sh, every sort through it |
| 7 | tests | done | diagram.test.sh 19La/19Lb (red first), 28s guard (red with a bare sort put back) |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | docs-manager 2.2.2, 0b78eea |
| 10 | tech-debt | done | PLUG-191: bare sorts in task, crew, delay, kickoff, remote-docs |
| 11 | reflection | done | root CLAUDE.md Shell Conventions: sort bytewise; docs-manager CLAUDE.md csort; README Upgrading 2.2.2 |

## Why

`fingerprint()` in `scripts/diagram.sh` pipes `watch_files` through a bare `sort`, which follows the shell locale.
Under a non-C locale (seen with `uk_UA.UTF-8`) some file names in a watched directory order differently from
bytes, so the digest differs: a diagram blessed under `C` reads STALE under the user's locale, and
`diagram index --write` then writes a false *may be stale* notice into its host doc. A consumer project with a
bytewise port of `check` saw the plugin and its port disagree on exactly the diagrams that watch such directories;
`LC_ALL=C docs.sh check` made them agree.

## What

- Force `LC_ALL=C` for every sort that feeds a committed value (fingerprint; also index listings if they sort).
- A test: a watched dir with names whose order differs between `C` and a UTF-8 locale gives one stamp in both.

## Implementation

- `csort() { LC_ALL=C sort "$@"; }` in `docs-manager/scripts/lib.sh`. All 18 sorts in advice, diagram, docs,
  external, lib and survey go through it, including the `_index.md` listings, which drifted the same way.
- Tests: 19La (bless under C, check under a UTF-8 locale: fresh) and 19Lb (index written under C, check under
  UTF-8: clean). Both were red before the fix. The cases skip on musl, which collates bytewise, so the host run is the one
  that can go red. 28s fails on any bare `sort` in shipped scripts, on every target.
- Verified: all six suites on the host, in `bash:5` (busybox), with gawk and mawk, without HOME, and from a standalone copy.

## Current State

Completed 2026-12-14 in 0b78eea.
