---
title: "process-lifecycle: a document (Claude Artifact) on moving a client-facing team's process onto the new approach"
status: completed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 14:22
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done |  |
| 2 | requirements | done |  |
| 3 | assessment | skipped | document task, no code |
| 4 | poc | done | runs in the gitignored sandbox |
| 5 | domain-lens | skipped | document task, no code |
| 6 | architecture | skipped | document task, no code |
| 7 | tests | skipped | document task, no code |
| 8 | subtasks | skipped | document task, no code |
| 9 | implementation | done |  |
| 10 | tech-debt | skipped | document task, no code |
| 11 | reflection | done |  |

## Description

A how-to for moving a client-facing team's process (not named here: the repo is public) onto process-lifecycle.
The focus is the actions, step by step, and what is different afterwards; how the plugin works inside is
PLUG-175's, and the overview for the team is PLUG-176's.

What it should cover, to be shaped at requirements:
- the actions, in order, as done in the local sandbox: the team's documents → a library of definitions
  (zones → sub-processes, artifacts → steps with needs, modules → questions with when, the client gate →
  an approval with rework:), contacts per layer, the project's own process calling the team's, lint until
  clean, a first run;
- what a person does differently afterwards, per role, and what Claude does;
- before / after for each part of the current process (the sandbox README's table is the starting point);
- what the migration cannot carry over yet (the plugin's open tasks) and the process's own open decisions.

Questions to anyone outside the team (the client, team A, another team): one working idea is the team's
existing External Questions log, another the plugin's own `request` + exchange folder; not settled, see
PLUG-178.

## Acceptance criteria

- A Claude Doc (Claude Artifact) in the user's claude.ai account, made with the Claude Docs tools, in
  Ukrainian (decided by the user); the user confirms before it is created.
- Nothing of it is committed: its working files, if any, live in the gitignored sandbox, since it names
  the team and its process; only this neutral task is committed.
- Examples come from real runs in the sandbox, not typed by hand.
- Each action is one a reader can repeat; the order is the one that worked in the sandbox.
- A before / after comparison per part of the process.

## Depends on

- PLUG-171 (0.12 iteration) committed.

## Result

- Claude Doc: https://claude.ai/artifact/Qwmbf1iYdK1jQB6CNqXiHd
- Migration document: the actions in the order that worked in the sandbox, a before / after per part of the process.
- Nothing of the working files is committed: they live in the gitignored sandbox.

## Current State

Completed. The doc is in the user's claude.ai account; changes to it are made there.
