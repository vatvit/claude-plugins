---
title: "process-lifecycle: keep the previous answer of a stale question in one command"
status: proposed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:36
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

Found in a trial run: a team's client-facing process (an iteration cycle over ~30 artifacts, a client gate) written as
process-lifecycle 0.11 definitions in a local, uncommitted sandbox and driven through two iterations.

When a file input or an early answer changed, every question below it went stale and had to be answered
again, one `record` each, though most answers did not change (9 module questions of a project profile).

## Acceptance criteria

- `record <run> <step> keep` (or an equivalent) re-records a stale question's previous answer, checked like
  any answer; several steps in one call.
- A step that never had an answer, or is not stale, is refused with a reason.
- The telemetry counts a kept answer as clean (not a rework).

## Depends on

Nothing; touches the same files as the iteration task, so best done after it.

## Current State

Proposed 2026-12-07.
