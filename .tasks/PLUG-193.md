---
title: "task: /task health without an epic — the whole open backlog, or the open tasks with a tag"
status: completed
type: feature
priority: medium
tags: ["task-plugin"]
created: 2026-12-15 07:24
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-189 health; the 2026-12-15 backlog review |
| 2 | requirements | done | per Acceptance Criteria |
| 3 | assessment | done | the member read is the one seam: filter by epic, or by open + tag |
| 4 | poc | skipped | small change |
| 5 | domain-lens | skipped | no domain terms |
| 6 | architecture | done | --backlog on epic-dashboard.sh; health_json unchanged |
| 7 | tests | done | health.test.sh H9-H9m, seen red; 3 mutations red |
| 8 | subtasks | skipped | one release |
| 9 | implementation | done | task 1.9.0 |
| 10 | tech-debt | done | none |
| 11 | reflection | done | health.md, SKILL.md, scripts.md, READMEs, plugin CLAUDE.md |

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

## Implementation (2026-12-15, task 1.9.0)

- `epic-dashboard.sh <tasksDir> <prefix> --backlog [--tag T] [health options]` prints
  `{"scope":"backlog"[,"tag":"T"],"open":N,"health":{...}}`. One implementation: the member read gained a second
  filter (every task but epics, with `--tag` those carrying the tag whole), and `health_json` reads the same rows.
  Epics themselves are left out: their members are in, and an epic stays `in-progress` for weeks by design.
- `--tag` without `--backlog`, and `--mode` with it, are usage errors (2).
- `health.md`: the backlog form, when to run it unasked (a backlog review, "what is the situation", picking the next
  task when most are in no epic); its answer is a reply, not a "Where we stand" section.
- Tests: H9-H9m (a loose task named by a later commit is `maybe_done`, an epic member still is; stale over loose
  tasks; tag narrows, whole tag only; options apply; errors; the epic form unchanged), 8 red before the code.
  Mutations (tag as prefix, epics counted, no backlog filter) each red. Task suite green on host, container,
  no HOME, standalone; health under gawk and mawk too.
- On this repo: 5 open tasks, no leads (PLUG-153, the case that prompted this, is completed now).

## Current State

Completed in task 1.9.0.
