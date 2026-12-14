---
title: "Bytewise sort in every plugin: audit the bare `sort`s that feed a committed or compared value"
status: completed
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
| 1 | context | done | every bare sort in task, crew, delay, kickoff, remote-docs |
| 2 | requirements | skipped | the task's own scope |
| 3 | assessment | done | also awk's string `<` in task's list renderer: a host-only failure already at HEAD |
| 4 | poc | skipped | pattern proven in docs-manager 2.2.2 |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | per-plugin csort; task ccoll for awk ordering |
| 7 | tests | done | guard per plugin, locale cases in remote-docs and task; each seen red |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | task 1.8.0, crew 2.8.1, delay 2.1.3, kickoff 0.12.1, remote-docs 1.4.1 |
| 10 | tech-debt | skipped | none |
| 11 | reflection | done | root CLAUDE.md sort rule |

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

## Implementation

- Every `sort` in shipped scripts goes through a per-plugin `csort() { LC_ALL=C sort "$@"; }` in `lib.sh`
  (task, crew, delay, kickoff, remote-docs; docs-manager had it from PLUG-185).
- A guard in one suite per plugin greps its shipped scripts for a bare `sort` (port, core, delay, kickoff, remote
  suites). Each guard was seen red by putting one bare `sort` back.
- Behaviour cases where the order reaches output: remote-docs CD1L (`status` lists cards in one order under C and a
  UTF-8 locale), task `created.test.sh` (`sort=created` the same under C and UTF-8). Skipped where no locale collates
  differently from C (musl).
- Found on the way: task's list renderer orders with awk's string `<`, which macOS awk compares by `LC_COLLATE`.
  `created` (2 checks) and `tags` (1 check) were red on the host at HEAD already, under `uk_UA.UTF-8`; the container
  could not see it. Fixed with `ccoll` (task `lib.sh`): `LC_COLLATE=C`, the user's `LC_CTYPE` kept so UTF-8 titles
  still pad by characters. Root CLAUDE.md's sort rule names the awk trap too. No other plugin orders strings in awk.
- Verified: task, crew, delay, kickoff, remote-docs suites green on the host and in their containers.

## Current State

Completed 2026-12-15.
