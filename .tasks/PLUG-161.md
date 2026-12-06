---
title: "process-lifecycle 2 — a run of a linear process"
status: completed
epic: process-lifecycle
priority: high
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | ## Context |
| 2 | requirements | done | ## Requirements |
| 3 | assessment | done | builds on 0.1.0's parser and graph.awk; `when` parsing moves to graph.awk (lint + run share it) |
| 4 | poc | skipped | no unknowns |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | ## Architecture |
| 7 | tests | done | run.test.sh R1–R16 (44 checks) red first; home H4; mutate.sh +8 run mutations, 18/18 killed |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | run.awk; process.sh start/next/record/status/runs; lib.sh config, project root, lock; graph.awk whenterms/order/row shared |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | references/run.md; plugin CLAUDE.md invariants (log is the only state; scripts never execute run:) |

## Description

Start a run of a definition, take the next node, record its result, stop at an approval, and resume after `/compact` or in a new session from the run file. The run keeps a snapshot of its definition version (vision, point 6). Decides the default location of definitions and runs in a project.

Background: [vision](../docs/process/vision.md).

## Context

PLUG-160 shipped `lint`/`show` (0.1.0); its `## Result` and the plugin's `CLAUDE.md` (invariants: only
parse.awk reads markdown, graph logic once in graph.awk) are the starting point. Vision points 2, 4, 6, 8
govern this slice. No parallel-session collisions (crew silent).

## Requirements

Decided here (autonomous run; the user may revisit):
- **Where things live** (configurable in `.process-lifecycle.json`, every key optional):
  definitions in `<project>/processes/` (`definitions`), runs in `<project>/.process-lifecycle/runs/`
  (`runs`). Definitions are committed; whether runs are committed is the project's choice.
- **A run is a directory**: `run.md` and `defs/` — a copy of every definition the run can reach (its
  process and every call/map child), taken at start. The run reads only its copy, so a later edit of a
  definition never changes it. (The vision's per-version shared cache is an optimisation, deferred: the
  files are small.)
- **`run.md` is the single source of state**: frontmatter (run, process, version, started) and an
  append-only `## Log` table, one row per event (`input`, `done`, `answer`, `approve`, `skip`, `fail`).
  Every view is derived from it, so the file alone is enough to resume.
- **`when` is evaluated in this slice** (a linear process may still skip a node): a false condition
  logs a `skip`. A ref with no answer (its node was skipped) makes `=` false and `!=` true.
- **The plugin never executes a node's `run:`.** Claude does, as the instruction says. The scripts only
  read and append.
- `call`/`map` run in PLUG-163, waits in PLUG-164: until then such a node is recorded by hand.

Commands: `start <process> [name=value]...`, `next <run>`, `record <run> <node> <event> [value]
[--by who]`, `status <run>`, `runs`.

## Architecture

- parse.awk gains `T` records (a node's instruction text, fences included).
- graph.awk gains `whenterms()` (one parser for lint and run) and `row()` (one layout for show and status).
- `run.awk` (with graph.awk) loads the run's records and log: states, readiness, `when`, auto-skips;
  modes `next`, `status`, `check` (validates a record before it is appended).
- `process.sh` gains the commands; `lib.sh` gains config, project root, run paths, a mkdir lock around
  check-and-append.

## Depends on

PLUG-160 (slice 1).

## Acceptance criteria

- `run` creates a run file pinned to a definition snapshot; a later edit of the definition does not change it
- the next runnable node is derived from `needs`; L4 nodes run their script; an approval stops the run until recorded
- the run file alone is enough to resume
- where definitions and runs live by default is decided and written in the plugin docs

## Result

- 0.2.0: `start`, `next`, `record`, `status`, `runs` (references/run.md). Green on host and bash:5.
- Found: a sub-process started alone has no caller to approve its AI steps, so the snapshot's lint
  refuses it (`uncovered`); `start` says so and names the two ways out. Correct by vision point 4.
- `on-fail` semantics decided here: retry N = N+1 attempts; escalate waits for a human's done or fail.

## Current State

Done 2026-12-06, committed with slices 1–4 as release 0.4.0. Next: PLUG-162.
