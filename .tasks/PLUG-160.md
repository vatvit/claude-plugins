---
title: "process-lifecycle 1 — definition file, lint and show"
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
| 2 | requirements | done | ## Requirements; format spec → plugin `references/format.md` |
| 3 | assessment | done | new directory, no code to change; shared root files touched last |
| 4 | poc | skipped | no unknowns: awk record parsing is the repo's established pattern |
| 5 | domain-lens | skipped | no domain model beyond the vision's |
| 6 | architecture | done | ## Architecture |
| 7 | tests | done | 42 cases in 4 suites (lint 30, show 7, home 3, standalone 2), red before the code; `mutate.sh`: 10/10 killed |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | process.sh, lib.sh, parse.awk, graph.awk, lint.awk, show.awk; skill, README, CLAUDE.md; root files |
| 10 | tech-debt | done | none taken; thresholds are constants until PLUG-166 |
| 11 | reflection | done | plugin CLAUDE.md invariants; vision status; prototype's format section → link to format.md; root vocabulary |

## Description

The first slice of the plugin, released as 0.1.0: the definition format from the [paper prototype](../docs/process/prototype-plugin-release.md) becomes real. A user writes a process in a file; `lint` reports what is wrong with it; `show` prints the derived order as a tree. The plugin skeleton (plugin.json, marketplace entry, skill, README, CLAUDE.md, test harness in Docker) comes with it.

Background: [vision](../docs/process/vision.md).

## Context

**Epic:** PLUG-159. Knowledge lives in `docs/process/vision.md` (agreed points 1–11) and
`docs/process/prototype-plugin-release.md` (format candidate + findings); this task does not restate them.

**Prior decisions (do not re-litigate):** dependencies, not order, are the primitive (vision 9); a
question is a kind of node (10); every L1–L3 node is approved somewhere (4); kickoff keeps its own
engine (11); plugins depend on each other only optionally.

**Patterns to match:** kickoff (newest plugin): `scripts/lib.sh` sourced by every script, awk programs
beside it, `scripts/test/{helpers.sh,all.sh,*.test.sh}` with `check`/`summary`; tests run on the host
and in `bash:5` (`docker run --rm -v "$PWD":/w -w /w bash:5 bash <plugin>/scripts/test/all.sh`).
Standalone proof as in `task/scripts/test/port.test.sh`. Root files to touch at release:
`.claude-plugin/marketplace.json`, root `CLAUDE.md` (structure, table, vocabulary), root `README.md`;
`scripts/check-descriptions.sh` must pass (≤250-char description, `## Upgrading` in the README).

**Parallel-session collisions:** none. The crew in this repo has been silent for ~57 days; no task is
in progress besides this epic. The new plugin is a new directory; root files are edited last.

## Requirements

The definition format and every lint rule are specified once, in the plugin's
`skills/process/references/format.md`. In short:
- one process per file; frontmatter `process`, `version`, optional `inputs`, `outputs`, `title`;
- one `### <id>` section per node; consecutive `key: value` lines under it, then free instruction text;
- `lint <path>...` (files or directories) prints `file:line: ERROR|WARN <code> message`, exit 1 on any error;
- `show <process-id> <path>...` prints the derived order, children of `call`/`map` expanded.

## Architecture

- `scripts/parse.awk` turns definition files into tab-separated records (`P` process, `N` node,
  `K` unknown key, `E` parse error); nothing else reads markdown.
- `scripts/graph.awk` holds the graph functions both consumers need (load records, layers, reachability).
- `scripts/lint.awk` and `scripts/show.awk` read the records, each with `graph.awk`.
- `scripts/process.sh` is the one entry point (`lint`, `show`), sourcing `scripts/lib.sh`.
- No config file and no HOME use in this slice: thresholds are constants in `graph.awk`
  (configurable is PLUG-166).

## Acceptance criteria

- the plugin-release prototype exists as definition files and `lint` passes on them
- `lint` reports: a duplicate id, a `needs` naming no node, a dependency cycle, an unknown `kind` or `level`, a `when` reading something other than answers or data, an L1–L3 node with no approval covering it
- `show` prints the tree of derived order; nodes with no dependency between them are shown as one group
- bash 3.2 + awk, BSD and GNU, no HOME needed; suite runs in Docker and in a standalone copy
- root CLAUDE.md plugin table and vocabulary, root README section, marketplace entry

## Result

- `process-lifecycle` 0.1.0: `lint` (24 rules, `references/format.md`) and `show` (layers, call/map
  expanded, cycles listed apart). Fixtures: the plugin-release definitions, judgements turned into
  question nodes; `lint` passes on them.
- Green on the host (bash 3.2, BSD awk) and in `bash:5` (busybox); standalone copy green; HOME unset,
  missing, read-only covered.
- Marketplace entry, root CLAUDE.md (structure, table, vocabulary), root README section;
  `check-descriptions.sh` passes.
- Found on the way: crew owns the trigger word *inbox* — PLUG-164 must name its view differently.

## Current State

Done 2026-12-06, committed with slices 1–4 as release 0.4.0. Next: PLUG-161.
