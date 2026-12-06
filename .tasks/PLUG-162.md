---
title: "process-lifecycle 3 — question nodes"
status: completed
epic: process-lifecycle
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 11:45
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-161 already asks, records and skips; what is left: a default that depends on answers, the syntax doc |
| 2 | requirements | done | `default: <v> if <cond>; <v>` — first true wins; conditions validated like `when`; the question tool in run.md |
| 3 | assessment | done | small: graph.awk defaults(), lint checkcond() shared by when/default, run.awk condok()/dflt() |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | as in assessment; no new file |
| 7 | tests | done | lint L22–L23, run R17, red first; mutate +2 (20/20 killed) |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | 0.3.0 |
| 10 | tech-debt | done | none |
| 11 | reflection | done | format.md: defaults, XLSForm note; run.md: ask with the question tool |

## Description

A question is a kind of node (vision, point 10): options, a default that may depend on earlier answers, a `when` condition; Claude asks it with its own question tool and the answer is recorded in the run.

Background: [vision](../docs/process/vision.md).

## Depends on

PLUG-161 (slice 2).

## Acceptance criteria

- a question node is asked, its answer recorded and readable by later `when` and defaults
- a node whose `when` is false is skipped and shown as skipped
- the condition syntax is documented (borrowing from XLSForm where it fits)

## Result

- Most of the slice landed with PLUG-161 (answers recorded, `when` read, false `when` skipped and shown).
- 0.3.0 adds a default that depends on earlier answers; one condition parser and one checker serve
  `when` and `default`.

## Current State

Done 2026-12-06; committed with slices 1–4 as release 0.4.0. Next: PLUG-163.
