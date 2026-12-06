---
title: "process-lifecycle 6 — re-run on staleness"
status: proposed
epic: process-lifecycle
priority: medium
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

A run records the versions of its inputs; when an input changes, the nodes below it are marked stale and only they are redone (vision, point 9; lessons from an earlier attempt).

Background: [vision](../docs/process/vision.md).

## Depends on

PLUG-161 (slice 2).

## Acceptance criteria

- a changed input marks every node below it stale, and nothing else
- a re-run redoes only stale nodes and keeps the rest
- status shows why a node is stale

## Current State

Filed 2026-12-06 with the epic. Not started.
