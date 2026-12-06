---
title: "process-lifecycle 7 — telemetry and the automation ladder"
status: proposed
epic: process-lifecycle
priority: low
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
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

Each node's result is logged: duration, retries, human edits after AI, escalations. A report lists nodes that are candidates to move up the ladder (e.g. L2 accepted without edits N times) or down.

Background: [vision](../docs/process/vision.md).

## Depends on

PLUG-161 (slice 2).

## Acceptance criteria

- the run log holds per-node telemetry
- a report names ladder candidates with the evidence
- the thresholds are configurable with working defaults

## Current State

Filed 2026-12-06 with the epic. Not started.
