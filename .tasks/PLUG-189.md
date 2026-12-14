---
title: "task — a register health pass for an epic: stale in-progress, done but not closed, waiting on the user or on another team, duplicates; and a dated 'where we stand' summary"
status: completed
type: feature
priority: medium
tags: ["task-plugin"]
related: [PLUG-082, PLUG-190]
created: 2026-12-14 21:00
---

# PLUG-189

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | epic-dashboard.sh, read-tasks records, the field report |
| 2 | requirements | skipped | the Decision section |
| 3 | assessment | done | the dashboard already holds the members; git gives the ages |
| 4 | poc | skipped | small |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | --mode health in epic-dashboard.sh, one awk pass for the leads |
| 7 | tests | done | health.test.sh, 25 cases; each rule mutated red |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | task 1.8.0 |
| 10 | tech-debt | skipped | none |
| 11 | reflection | done | commands/health.md, scripts.md, task CLAUDE.md |

## Why

Field report from a consumer project (2026-12-14). A solo user with one Claude session asked "what are we working
on, what is the goal, the priority, the value?". The answer came from memory, because the register had drifted:
- done tasks were still `in-progress`;
- tasks were written for a goal the user had since retired, and nobody reviewed them;
- the epic's title still named that retired goal;
- a decision had waited on the user for six days unnoticed;
- one of the user's three areas had no task at all.

A one-off subagent audit found all of it in four minutes. The project then wrote a local script and skill to repeat
the audit. That is the wrong home: it is generic to any project using the task plugin.

`epic-dashboard.sh` gives statuses and a work queue. It says nothing about health.

## Scope (draft)

- **A read-only script** (e.g. `register-health.sh <tasksDir> <prefix> <epic-ref…>`) that groups an epic's open tasks
  into leads:
  - **STALE**: `in-progress` with no change to its file in git for N days (configurable).
  - **WAITS ON USER**: the newest line matching configurable markers (default English phrases such as "waits on the
    user", "the user's call / eye / approval"). Shows the age since the file last changed.
  - **WAITS ON EXTERNAL**: an id of another tracker beside a wait or order word. The id pattern is configurable.
  - **MAYBE DONE**: commits mentioning the id after its last status change.
  - **MAYBE DUPLICATE**: open tasks in the epic with near-identical titles.
- **A command or skill section** (`/task health <epic>`, name to be decided). Claude opens every lead and judges it:
  close, append a re-scope note, reject a true duplicate, or put it on the "waits on you" list with its exact
  question. Claude does not act on the grep alone.
- **A dated "where we stand" section** appended to the epic or a named plan task. It holds:
  - goal and value;
  - per area: built / not built / next;
  - waits on the user, with ages;
  - waits on another team.
  At most one per day. It is the answer to "where are we" after a context reset.
- Params are data. An unknown epic ref is an error.

## Notes

- The consumer's lint caught `| grep -q` under `pipefail` in the first draft. Avoid that pattern.
- The status rule stands: Claude changes a status only where the user granted it. The health pass reports, and the
  grant decides whether Claude applies.

## Decision (2026-12-14, agreed with the user)

- **No new script: a mode of the dashboard.** `epic-dashboard.sh <tasksDir> <prefix> <epic> [--mode status|health]`.
  `status` stays the default, so every existing caller is unchanged. `health` reuses the same epic resolver and
  member read, and adds the leads (STALE, WAITS ON USER, WAITS ON EXTERNAL, MAYBE DONE, MAYBE DUPLICATE) to the
  JSON. The precedent is `list-tasks.sh` (`list | summary | digest`). DRY: one reader of an epic, never two.
- **The plugin's users (Claude sessions) must know the tool exists and when to pick it.** The SKILL.md and the
  command doc say what `health` gives beside `status`, and when to run it: after a context reset, when asked
  "where are we", and before planning the next work.

## Implementation

- `epic-dashboard.sh … [--mode status|health]`, status the default and byte-identical (H1). Health adds a `health`
  object for open members: `stale` (in-progress, unchanged in git for `--stale-days`, default 7), `waits_user` (the
  newest line with a marker phrase; `--user-marker` replaces the defaults), `waits_external` (another tracker's id
  beside a wait word; `--external` ERE, our own prefix never foreign), `maybe_done` (a commit naming the id newer
  than the file's last change), `maybe_duplicate` (near-identical titles). Outside git, ages come from mtime and
  `maybe_done` is empty. `TASK_NOW` stands in for the clock. Every param is data; a bad one is exit 2.
- `_TASK_TEXT_AWK` in `lib.sh`: `esc` (the dashboard had two copies) and `cut` (UTF-8 safe, byte comparisons
  because musl rejects a byte range in a regex bracket), shared with `context-gather.sh` (PLUG-190).
- `/task health <epic>` (`commands/health.md`): when to run it unasked (after a context reset, before "where are we",
  before planning), how to judge each lead (never act on the lead alone; statuses only as granted), and the dated
  "Where we stand" section, at most one per day. The router, `do.md`'s epic flow, `scripts.md`, the READMEs and the
  skill's trigger phrases name it.
- Tests: `health.test.sh` (25), fixture repo with dated commits. The stale rule, the id boundary and the UTF-8 cut
  were each broken once to see their checks go red. Green on the host and in the task-test container.
- This repo has no epic with open members today, so the fixture is the only run.

## Current State

Completed 2026-12-15 (task 1.8.0).
