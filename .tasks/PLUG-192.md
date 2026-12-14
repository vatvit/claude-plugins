---
title: "task: set-step.sh — set one workflow row's status and note, the one writer of the workflow table"
status: proposed
type: feature
priority: medium
tags: ["task-plugin"]
created: 2026-12-15 00:34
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

The workflow table is the task's state, yet nothing writes it but hand edits. Closing a task means filling eleven
rows; a session does it with an ad-hoc inline script each time. One such edit wrote `status: completed-progress`
into three task files (a replace that matched more than the table row), committed and unnoticed until another
script printed it.

## Scope (draft)

- `set-step.sh <tasksDir> <prefix> <id> <step> <done|skipped|in-progress|—> [note]`: one row, matched by step name,
  diff-guarded, temp file + `mv`. Several rows in one call from stdin (`step<TAB>status<TAB>note`).
- Refuses an unknown step or status (exit 2); never touches anything outside the table; params are data.
- `set-status.sh` refuses to write a status outside the six valid ones, and `read-tasks.sh` or `/task list` reports
  a file that has one, so a damaged file is seen at once.

## Acceptance

- Filling a whole table is one call; a test proves the frontmatter and body are byte-identical outside the rows.
- A task with an invalid status is reported by the list.
