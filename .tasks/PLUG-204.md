---
title: "context-recall 6 — context-gather: an epic links its sub-tasks, and a task links the tasks it names"
status: completed
type: feature
epic: context-recall
priority: high
tags: ["task-plugin"]
related: [PLUG-195]
created: 2026-12-15 14:13
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | second register baseline 0/15: epic gets no sub-tasks; named ids unlinked |
| 2 | requirements | done | Acceptance above |
| 3 | assessment | done | linked() in context-gather.sh |
| 4 | poc | skipped | measured directly |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | NAMED from the own body; sub-task by epic-name or id; weight 3 |
| 7 | tests | done | C19-C19e, seen red; 5 mutations red |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | context-gather.sh; measured: register 1 10/15 lost 0; register 2 0 -> 1/15 lost 0 |
| 10 | tech-debt | done | the 12-row cap and newest-three cut 3 linked cases on register 2: PLUG-201 |
| 11 | reflection | done | header comment; release notes with the epic |

## Why

Second consumer register, baseline 0 of 15. Three cases are an epic whose binding quote sits in a sub-task: the
linked section knows the epic of a task, but an epic (`epic-name:`, no `epic:`) gets none of its sub-tasks. One
to two cases are a task that names another task in its body; only tasks that mention this one are linked.

## Acceptance

- For an epic, its sub-tasks (`epic:` = its `epic-name` or id) are linked, labelled `sub-task`.
- A task id named in this task's body (not only in a dependency line) is linked, labelled `named here`.
- Their place in the link order is decided by measurement on both consumer registers (context-eval.sh,
  `--baseline`): no case lost on either.

## Result (2026-12-15)

Measured with context-eval.sh against each register's previous run: register 1 10 of 15, lost 0, gained 0 (named
rows took 2–7 of 12 in four extracts, pushing nothing binding out); register 2 1 of 15 from 0, lost 0, gained the
case a named task held. On register 2 three more cases are now linked but cut by the 12-row cap or the newest
three (PLUG-201); the cap orders equal links by id, so an epic's early sub-tasks are cut first.

## Current State

Implemented and measured; released with the epic's next slices.
