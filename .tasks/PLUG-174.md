---
title: "process-lifecycle: `status` keeps its columns when an answer is long"
status: proposed
priority: low
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:36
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

Found in a trial run: a team's client-facing process (an iteration cycle over ~30 artifacts, a client gate) written as
process-lifecycle 0.11 definitions in a local, uncommitted sandbox and driven through two iterations.

`status` prints a step's state as `answer:<value>` in a 16-wide column; a long answer (a sentence from
team A) pushes the step id and kind out of line.

## Acceptance criteria

- The state column is cut to its width with an ASCII marker (`...`); the full value stays in the log and
  in `next`.
- ASCII only, per the plugin invariant.

## Depends on

Nothing.

## Current State

Proposed 2026-12-07.
