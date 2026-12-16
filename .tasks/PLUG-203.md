---
title: "context-recall 5 — reflection: the user's binding decisions lifted from tasks into docs, where the context step finds them"
status: proposed
type: feature
epic: context-recall
priority: low
tags: ["task-plugin"]
related: [PLUG-195]
created: 2026-12-15 14:01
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

The binding quotes live in task files, while the user's working model puts knowledge in `docs/` and keeps tasks
as history. Three misses after 1.10.0 (an unlinked task, a docs original reached only through a copy, a docs rule
with one shared word) would be found by the docs section if the decision were written there.

## Open (the user decides)

Whether the reflection step should ask "is there a decision of the user here that outlives the task?" and move
it into `docs/`, and how far that goes (a decisions log, or the doc the decision is about).

## Acceptance

Defined after the decision.
