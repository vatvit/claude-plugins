---
title: "process-lifecycle: a document (Claude Artifact) for a client-facing team on the new approach and how it differs from their process"
status: completed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 14:18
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

A document for a client-facing team (not named here: the repo is public) of how running their process on
process-lifecycle works, and how it differs from the way they run it today. Less technical than PLUG-175:
the audience runs the process, not the plugin.

Source: the local sandbox where their client-facing process was rewritten as process-lifecycle definitions and
driven through iterations (gitignored, uncommitted). The comparison table there (their artifacts, zones,
modules, iteration cycle, client gate → nodes, sub-processes, when, approvals, rework) is the starting point.

What it should cover, to be shaped at requirements:
- what stays the same: their artifacts, roles, "AI prepares, a human decides";
- what changes: the order is derived, not written; every AI step is approved; a run remembers where it is;
- an iteration: new client information → the user chooses where rework starts → only what is built on it is
  redone (0.12);
- who waits for whom (`waits`), questions to people outside the team (`request`, exchange folder);
- what is still open in their process (the "needs decision" list) and what the plugin does not do yet.

Questions to anyone outside the team (the client, team A, another team): one working idea is the team's
existing External Questions log, another the plugin's own `request` + exchange folder; not settled, see
PLUG-178.

## Acceptance criteria

- A Claude Doc (Claude Artifact) in the user's claude.ai account, made with the Claude Docs tools, in
  Ukrainian (decided by the user); the user confirms before it is created.
- Nothing of it is committed: its working files, if any, live in the gitignored sandbox, since it names
  the team and its process; only this neutral task is committed.
- Examples come from real runs in the sandbox, not typed by hand.
- Little command syntax: screens and outcomes, not flags.

## Depends on

- PLUG-171 (0.12 iteration) committed; PLUG-172 (the request text for an outside respondent) helps the
  part about questions to the client.

## Result

- Claude Doc: https://claude.ai/artifact/Xa537bmRsspHExq9TPH1RV
- Document for the client-facing team: how the approach works and how it differs, screens and outcomes from sandbox runs, little command syntax.
- Nothing of the working files is committed: they live in the gitignored sandbox.

## Current State

Completed. The doc is in the user's claude.ai account; changes to it are made there.
