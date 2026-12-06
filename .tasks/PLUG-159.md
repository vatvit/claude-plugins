---
title: "EPIC: process-lifecycle — any process described as steps that Claude drives, nested, moving from human to script"
status: in-progress
type: epic
epic-name: process-lifecycle
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | — | |
| 2 | requirements | — | |
| 6 | architecture | — | |
| 8 | subtasks | — | |
| 9 | implementation | — | |
| 11 | reflection | — | |

## Goal

A new plugin `process-lifecycle`, starting at 0.1.0: a process is written down as a graph of nodes
(question, action, approval, call, map) with dependencies; Claude drives a run of it, waits for people,
and shows which steps can move up the automation ladder to scripts. The vision, the agreed points and
the open questions are in [docs/process/vision.md](../docs/process/vision.md); the first test of the
format is the [paper prototype of a plugin release](../docs/process/prototype-plugin-release.md).

## Scope

Seven vertical slices, one sub-task each:
1. definition + lint + show
2. a run of a linear process (snapshot, next node, record, approval, resume)
3. questions (options, defaults, `when`)
4. nesting (`call`, `map`, child runs, approval digest)
5. waits and inbox
6. re-run on staleness
7. telemetry and the ladder

Slice 1 → 2 is a chain (shared parser and run model); after 2, slices 3–7 are independent and may run
in parallel sessions.

## Out of scope

- Any API use: subscription and sessions only.
- Moving `kickoff` onto the plugin (vision, point 11).
- A process library shared across a company and how a person connects it (open question in the vision).

## Success criteria

- The plugin-release prototype is a real definition file that passes `lint`, and a run of it can be
  driven to the commit approval.
- Works standalone (no sibling plugins), bash 3.2 + awk, BSD and GNU, without HOME.
- Every slice ships with tests in Docker; the root `CLAUDE.md` and README list the plugin.

## Current State

Created 2026-12-06 from the vision discussion. Sub-tasks PLUG-160 … PLUG-166 filed (slice 1 … 7); none started.
