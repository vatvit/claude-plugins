---
title: "process-lifecycle 7 — telemetry and the automation ladder"
status: completed
epic: process-lifecycle
priority: low
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | vision: ladder moves on run data; 0.6 log rows |
| 2 | requirements | done | ## Decisions |
| 3 | assessment | done | one new file (ladder.awk), a run.awk mode, one command |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | run.awk telemetry (per run) → sort by start → ladder.awk (across runs); thresholds via threshold() |
| 7 | tests | done | ladder.test.sh D1–D5, red first (11 failing); mutate +7 |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | 0.7.0 |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | run.md: The ladder report; README, SKILL triggers |

## Description

Each node's result is logged: duration, retries, human edits after AI, escalations. A report lists nodes that are candidates to move up the ladder (e.g. L2 accepted without edits N times) or down.

Background: [vision](../docs/process/vision.md).

## Depends on

PLUG-161 (slice 2).

## Acceptance criteria

- the run log holds per-node telemetry
- a report names ladder candidates with the evidence
- the thresholds are configurable with working defaults

## Decisions

Decided here (autonomous run; the user may revisit).
- **Telemetry is derived, not written.** Every log row already carries its time, and fails, resets and
  approval outcomes are rows. Duration is from when the step became ready (its last need's result, or
  the run's start) to its result. A second record of the same facts would be a second state (the
  plugin's invariant: the log is the only state).
- **"Human edits after AI"** is read as an approval above the step asking for changes: an outcome
  other than `accepted` or the approval's first option. Edits a human makes without saying so are not
  visible to any script.
- **Evidence counts only runs at the current level**, so moving a step resets its record.
- **Known limit:** a child run superseded by a redone call/map (an older generation) still counts as it
  was; its parent's rework is not traced down into it.

## Result

0.7.0: `ladder [process]` with up / down / same candidates and their evidence; `ladderUp` (5),
`ladderDown` (30), `ladderMin` (3) in `.process-lifecycle.json`, a bare number allowed. Green on the
host and in bash:5; mutate.sh 47/47 killed (the first run found two test gaps, D5 and D6 now cover them).

## Current State

Done 2026-12-06, committed as release 0.7.0; epic PLUG-159 closed.
