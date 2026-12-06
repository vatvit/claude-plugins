---
title: "process-lifecycle 4 — nesting: call and map"
status: completed
epic: process-lifecycle
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-161/162 runs; parent snapshot already holds the child definitions |
| 2 | requirements | done | ## Decisions |
| 3 | assessment | done | run.awk gains spawn/kids/digest; process.sh children(), runawk with KIDS, typed settle; lint each/child-input |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | ## Decisions |
| 7 | tests | done | lint L24 (+L13/L16 updated), run R18–R23 (+R13 rewritten), red first; mutate +7 |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | 0.4.0 |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | format.md: each, child inputs, codes; run.md: child runs, digest |

## Description

A node may run another process: `call` (child run, parent waits) and `map` (a child run per item of a list produced by a node). A child gets only its own inputs. The approval above shows a digest of the child runs' AI nodes (vision, point 4).

Background: [vision](../docs/process/vision.md).

## Depends on

PLUG-161 (slice 2).

## Acceptance criteria

- `call` and `map` create child runs pinned to their versions at the parent's start
- a parent waits until its children finish; a failing child follows `on-fail`
- an approval shows the digest of what it covers; lint warns past a recommended size

## Decisions

- A child run is an ordinary run, id `<run>.<step>` or `<run>.<step>-<n>`, with a copy of the parent's
  `defs/` (pinned at the parent's start) and `parent`/`node` in its frontmatter; the parent logs `spawn`.
- A child's inputs are filled by name (caller's inputs, values of needed nodes); a map names its item
  input explicitly: `each: <input> in <list>`. lint: `each` (replaces `map-list`), `child-input`.
- A call/map step is done when every child is complete; a failed child fails the step by its on-fail;
  `retry` is refused by lint for call/map (re-running children is the staleness slice's job, PLUG-165).
- The parent derives child states in memory (runawk summary, recursive); a child's own log is settled
  only when the child is driven. A recursive settle was tried and removed: mutation testing showed it
  changed nothing observable.
- The approval's `next` prints `covers:` (AI steps above it) and one line per covered child run.

## Result

0.4.0. Suites green on the host and in bash:5; mutate.sh 27/27 killed.

## Current State

Done 2026-12-06; committed with slices 1–4 as release 0.4.0. Next: PLUG-164.
