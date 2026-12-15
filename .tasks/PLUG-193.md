---
title: "task: /task health without an epic — the whole open backlog, or the open tasks with a tag"
status: approved
type: feature
priority: medium
tags: ["task-plugin"]
created: 2026-12-15 07:24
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

## Why

The first real run of `/task health` (task 1.8.1, 2026-12-15, a backlog review of this repo) returned nothing for every
epic: all 7 open tasks were loose, in no epic. The review then found by hand, with the very rule health uses for
`maybe_done` (a commit naming the id), that PLUG-153 was done a month earlier and still `proposed`. Health's leads are
not about epics; scoping them to one hides most of a backlog where epics are the exception.

## Acceptance Criteria

- `/task health` with no epic covers every open task (proposed, approved, in-progress, blocked); `tag=<t>` narrows it.
- Same five leads and the same rules as the epic mode (PLUG-189); one implementation, not a copy: the epic mode passes
  its members, the backlog mode passes the open set.
- A fixture: a loose `proposed` task named by a later commit is reported `maybe_done`; an epic member still is too.
- `health.md` says when to run the backlog form unasked (a backlog review, "what is the situation").
- Host and container green; task version bumped.

## Current State

Approved by the user on 2026-12-15 during the backlog review.
