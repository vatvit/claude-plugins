---
title: "process-lifecycle: a technical document (Claude Artifact) on how the plugin works, for the user"
status: proposed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 14:18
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

A document for the user (the plugin's author) of how process-lifecycle works as of 0.12: the more
technical of two documents; the other, PLUG-176, is for a client-facing team, with fewer details.

What it should cover, to be shaped at requirements:
- the model: a definition is a graph of question / action / approval / wait / call / map nodes; the order
  is derived from `needs`; the L0 human … L4 script ladder; approval coverage;
- the pipeline: parse.awk (the only reader of markdown) → graph.awk → lint.awk / run.awk; process.sh;
- a run: the log is the only state; settle; stale steps and redo; child runs; reopen and rework (0.12);
  review: inputs and `reviewed`;
- libraries and full ids; request, exchange folder, contacts;
- lint codes, telemetry and the ladder report;
- one worked example end to end (a neutral example process, not the sandbox's).

## Acceptance criteria

- A Claude Doc (Claude Artifact) in the user's claude.ai account, made with the Claude Docs tools, in
  Ukrainian (decided by the user); the user confirms before it is created, since it is published there. Diagrams as the Docs diagram support allows.
- Every command and output shown in it is real: produced by the current scripts, not typed by hand.
- Diagrams for the pipeline and for a run's state changes.
- Nothing names the user's other projects, clients or people (the repo is public).

## Depends on

- PLUG-171 (0.12 iteration) committed, so the document shows the current behaviour.
