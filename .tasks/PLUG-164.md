---
title: "process-lifecycle 5 — waits and inbox"
status: proposed
epic: process-lifecycle
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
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

A run can wait for things outside the user and Claude: `approval(by)`, `input(from)`, `until(date)`, `check(script)` (vision, point 3). No daemon: a wait is checked when someone looks. `inbox` lists what waits for me.

Background: [vision](../docs/process/vision.md).

## Requirements

Decided with the user 2026-12-06: a `check` script is run by Claude, never by the plugin (the scripts
never execute a definition's text). The rest decided here:
- **Who a step waits for.** An approval's `by:` other than `user`, and a question's new `from:`, name
  someone outside the session. The step is ready as before, but shown as waiting on that person; whoever
  has the run records the answer when it arrives (`--by <person>`).
- **A new kind `wait`.** It needs nothing else to run and has exactly one of the following:
  - `until: YYYY-MM-DD[ HH:MM]` (UTC). Settle logs it `done` once the time has passed. Nothing runs in
    the background: it is checked when someone looks.
  - `check: <script> [args]`. `next` shows it; Claude runs it; when it passes, Claude records `done`; when
    it does not pass yet, nothing is recorded.

  lint checks:
  - `wait`: exactly one of `until` and `check`;
  - `until`: the date parses;
  - `check`: the line holds no shell metacharacters (`; | & $ ` < >`), so it is a script with plain
    arguments.
- **`waits [who]`** (not *inbox*, which is crew's word). It lists every waiting step across the project's
  runs, grouped by who or what it waits for. `who` filters the list.

## Depends on

PLUG-161 (slice 2).

## Notes

- *inbox* is crew's trigger word (root CLAUDE.md vocabulary): name this view differently, e.g. *what waits for me*.

## Acceptance criteria

- each wait kind blocks its node and is resolved by its own rule
- `inbox` lists approvals and inputs addressed to the user across the project's runs
- a `check` script receives params only as data

## Current State

Filed 2026-12-06 with the epic. Not started.
