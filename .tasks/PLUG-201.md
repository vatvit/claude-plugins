---
title: "context-recall 3 — context-gather: pointers to quotes that did not fit (overflow siblings, older quotes of a linked task)"
status: completed
type: feature
epic: context-recall
priority: medium
tags: ["task-plugin"]
related: [PLUG-195]
created: 2026-12-15 14:01
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | both registers: cut by newest three and the cap |
| 2 | requirements | done | Acceptance |
| 3 | assessment | done | linked(), section(), out() |
| 4 | poc | skipped | measured directly |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | pointer rows per file; 3x rows; a fifth of the budget of their own |
| 7 | tests | done | C20-C20r, seen red; mutations red |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | context-gather.sh pointers(); context-eval "pointed" |
| 10 | tech-debt | done | none |
| 11 | reflection | done | do.md, scripts.md |

## Why

Three of the five misses after 1.10.0 were quotes that existed but were cut: a sibling past the section cap, a
row past the cap, a related task's quote older than its newest three. A pointer (`TST-x: 6 more quotes, lines
12, 40, 41, 77`) costs ~60 bytes and tells the reader where to look.

## Acceptance

- Every linked task whose quotes did not all fit gets one pointer row with its remaining quote line numbers.
- Extract stays within ~3k tokens on the consumer registers.
- Measured with context-recall 1: no case lost; report how often the reader followed a pointer to a binding quote.

## Result (2026-12-15)

Linked-task quotes past the newest three or past the cap, and lines repeated in 3+ tasks (a copied ruling), become
pointer rows `<file>: lines a, b   (<link>)` in a last section, lines in file order; docs that name the task or its
epic's id, sit in a folder named the epic-name, or link into one, point to their user's-words lines. The section
holds 3x the cap and a fifth of `--budget` of its own (first measured: a 12-row cap and the shared budget cut the
rows that mattered). `context-eval.sh` counts a case whose phrase sits at a pointed line as "pointed". Measured:
register 1 10 found + 3 pointed of 15, register 2 3 + 5 of 15; no case lost in any run; largest extract 12.5 KB.

## Current State

Implemented, measured; in task 1.11.0.

## Addendum (2026-12-15, after a 50-case set)

The 50-case set on register 2 (8 found + 17 pointed, 25 missed) showed docs pointers missing the line that names
the task: it was past the 10 listed lines, or, being eligible as a rule, counted as shown though the rules section
cut it (cap, budget, or 200 characters). Now a doc's row lists its lines naming the task or the epic first, each
part labelled (`these lines name <id>`; `in a doc naming <id>`), one row a doc so the cap is not spent twice (two
rows lost a case on the first try), and a docs line not printed whole is pointed to. Register 2: 8 found + 22
pointed, 10 own, 10 missed (8 with no path; 2 known: front matter only, an epic row past its cap); nothing lost.
Register 1 unchanged at 10 + 3 of 15, largest extract 12.9 KB on either.
