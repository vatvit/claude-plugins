---
title: "Bytewise sort in every plugin: audit the bare `sort`s that feed a committed or compared value"
status: approved
type: refactor
priority: medium
tags: ["quality", "task-plugin", "crew-plugin", "delay-plugin", "kickoff-plugin", "remote-docs-plugin"]
related: [PLUG-185]
created: 2026-12-14 23:26
---

# PLUG-191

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

## Why

Tech debt from PLUG-185. A bare `sort` follows the user's `LC_COLLATE`: under `uk_UA.UTF-8` `a` sorts before
`B`, under `C` after. docs-manager wrote locale-dependent order into committed stamps and `_index.md`
listings; it now routes every sort through one `csort` helper (`LC_ALL=C sort`). The rule is in root
`CLAUDE.md` *Shell Conventions*.

On 2026-12-14, shipped scripts outside docs-manager held bare `sort`s: task 7, crew 7, delay 6, kickoff 2,
remote-docs 2 (task-roadmap and session-storage none).

## Scope

- Per plugin: find each bare `sort` whose order reaches a committed file, a digest, or a value compared
  across machines or sessions (`comm`, `join` and `uniq` need the same collation as their input). Make it
  bytewise through one helper in that plugin's `lib.sh`, the way docs-manager does.
- A sort that only orders output for a human may stay, but the helper is simpler to apply everywhere.
- remote-docs shares an engine with docs-manager (PLUG-183): check whether its copy carries the fix.

## Acceptance

- Each plugin with a fixed sort has a test showing the same result under `C` and a UTF-8 locale. It runs on
  the host, because musl collates bytewise and the container cannot go red. The test is seen red first.
- No bare `sort` is left in shipped code (a grep in each suite, like docs-manager's shebang check).

## Parallel work

One slice per plugin. They touch disjoint files and can run in parallel.
