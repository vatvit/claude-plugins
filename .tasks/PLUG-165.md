---
title: "process-lifecycle 6 — re-run on staleness"
status: completed
epic: process-lifecycle
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | vision point 9 and the lessons section |
| 2 | requirements | done | ## Requirements (decided autonomously; open to revisit) |
| 3 | assessment | done | no new file: events reset/version, two commands |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | run.awk uses()/reset()/changed() in apply; V lines from settle; process.sh versions(), redo, set |
| 7 | tests | done | run R27–R30, red first (14 failing); mutate +8 |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | 0.6.0 |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | run.md: Stale steps, events; vision status no longer carries a version |

## Description

A run records the versions of its inputs; when an input changes, the nodes below it are marked stale and only they are redone (vision, point 9; lessons from an earlier attempt).

Background: [vision](../docs/process/vision.md).

## Requirements

Decided here (autonomous run; the user may revisit). Re-work is driven by new information (vision,
lessons): redo the earliest affected step and everything built on it, nothing else.
- **`redo <run> <step> [reason]`** logs one `reset` row. The step and every step that needs it,
  directly or through others, become stale.
  - Their results stay in the log as history, but stop counting; each shows `stale: <reason>` until it
    is recorded again.
  - A stale call/map starts new child runs with a generation in the id (`<run>.<step>.g2-1`); the old
    ones stay as history.
  - An approval outcome such as `redo` does not reset anything by itself: Claude asks which step to
    redo, then runs `redo`.
- **`set <run> name=value`** changes an input. It makes stale every step that uses the input: one that
  needs it, reads it in `when` or `default`, or passes it to a child run by name. Everything below those
  steps goes stale too.
- **File versions.** An input whose value names a file in the project gets a `version` row (its `cksum`)
  at start. Whenever the run is looked at, a changed checksum logs a new `version`, and the steps using
  that input go stale with the reason `<path> changed`.
- The cascade is computed when the log is read (apply), so one row per event is enough.

## Depends on

PLUG-161 (slice 2).

## Acceptance criteria

- a changed input marks every node below it stale, and nothing else
- a re-run redoes only stale nodes and keeps the rest
- status shows why a node is stale

## Result

0.6.0: `redo <run> <step> [reason]`, `set <run> name=value`, file inputs versioned by checksum; a stale
step and everything below it are worked again, a stale call/map gets a new generation of child runs.
Green on the host and in bash:5; mutate.sh 40/40 killed.

## Current State

Done 2026-12-06, committed as release 0.6.0. Next: PLUG-166.
