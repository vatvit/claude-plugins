---
title: "context-recall 7 — context-gather: the user's words in docs (a docs line with a user marker is a quote, not only a rule)"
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
| 1 | context | done | register 2: 9 of 15 phrases in docs |
| 2 | requirements | done | Acceptance |
| 3 | assessment | done | docs pass in context-gather.sh |
| 4 | poc | skipped | measured directly |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | marked docs lines; tables owned by a user header or heading; no-word docs via pointers (PLUG-201) |
| 7 | tests | done | C5d-C5p, seen red; mutations red |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | context-gather.sh docs pass |
| 10 | tech-debt | done | a column named by a pronoun only is not matched (by design) |
| 11 | reflection | done | do.md |

## Why

Second consumer register: 7 of 15 binding phrases are in `docs/`, often as the cleaner current statement, on a
line that carries a user marker. The docs section takes rule lines that share the task's words; a marked quote
there is neither found by words nor shown as the user's words.

## Acceptance

- A docs line with a user marker is a quote: it joins the user's words when it shares the words, labelled with its
  doc path.
- Whether a marked docs line with no shared word is shown (and how it is reached) is decided by measurement.
- Measured on both consumer registers: no case lost.

## Result (2026-12-15)

A docs line with a user marker counts as the user's words, rule word or not; so does a row of a table whose header
row, or the heading of its section, names the user (header and separator rows count as nothing). Marked docs lines
sharing no word with the task are reached through pointers (PLUG-201). Measured: register 2 gained its two table
cases (0 → 3 found with PLUG-204), register 1 unchanged, nothing lost.

## Current State

Implemented, measured; in task 1.11.0.
