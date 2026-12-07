---
title: "process-lifecycle: keep the previous answer of a stale question in one command"
status: completed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:36
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | |
| 2 | requirements | done | |
| 3 | assessment | done | |
| 4 | poc | skipped | |
| 5 | domain-lens | skipped | |
| 6 | architecture | done | |
| 7 | tests | done | |
| 8 | subtasks | skipped | |
| 9 | implementation | done | |
| 10 | tech-debt | done | |
| 11 | reflection | done | |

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

## Decisions

1. A command of its own, `keep <run> <id>...`, not a `record` event: `record` takes one step, keep several.
   Steps are kept in the order given, each after the previous is logged, since a later one may need an
   earlier one; each goes through the same check as `record ... answer`.
2. The log row is an ordinary `answer` by `kept`: no new event, the log reads as before.
3. Telemetry: a question answered the same as before its reset (kept or typed) takes that reset back, so a
   kept answer is clean. `next` shows `previous answer:` with the keep command.

## Progress

- 2026-12-07: iteration.test.sh K1–K6 (K6 added when "keep skips the check" survived); 6 mutations, each
  seen red. Sandbox: after a redo of the profile, 8 module questions kept in one call. Host and bash:5 green.

## Result

process-lifecycle 0.14.0: `keep <run> <id>...` records stale questions' previous answers again, checked as
`record`; `next` shows the previous answer; the same answer again is not a rework in the ladder report.
Host and bash:5 green, mutate 89/89 killed.

## Current State

Completed and committed as 0.14.0.
