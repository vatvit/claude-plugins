---
title: "task: context-gather drops words common to most tasks (plugin and tag names), so the user's words section is on topic"
status: approved
type: improvement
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

The first real run of `context-gather.sh` over the 7 open tasks of this repo (2026-12-15): dependencies, the REJECTED
flag and precedent tasks were right, but "the user's words" was mostly off topic. A plugin name in a title
("docs-manager") splits into `docs` + `manager`, words found in a large share of all tasks, so the same unrelated quote
appeared for 5 of the 7 tasks, and with `need = 2` those two words alone satisfy the match.

## Acceptance Criteria

- Words found in more than a set share of task files (document frequency, computed in the same pass) are dropped
  from the match, or count as one word together; the dropped words are printed, so Claude can re-add one with `--words`.
- A fixture where a common word pair used to pull in an unrelated quote: it no longer does; an on-topic quote still does.
- The measured size over this repo's tasks stays within today's budget (max ~3.7 KB).
- Host, `LC_ALL=C` and container green; task version bumped.

## Current State

Approved by the user on 2026-12-15 during the backlog review.
