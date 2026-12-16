---
title: "context-recall 10 — context-gather: the awk program in files, its tuning numbers in one place"
status: completed
type: chore
epic: context-recall
priority: high
tags: ["task-plugin"]
related: [PLUG-198]
created: 2026-12-16 09:29
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | pre-release review of the epic |
| 2 | requirements | done | Acceptance |
| 3 | assessment | done | one awk program inside shell quotes |
| 4 | poc | skipped | direct |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | context-gather.awk run with -f after lib.sh text functions; constants at the top of BEGIN |
| 7 | tests | done | byte-identical: 41 extracts old vs new code on this register; suite on every target |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | context-gather.sh + context-gather.awk |
| 10 | tech-debt | done | none |
| 11 | reflection | done | see Result |

## Why

Found on the pre-release review of the epic. `context-gather.sh` is ~400 lines, most of it one awk program inside
shell quotes with global names. In this epic that shape cost three defects: two name clashes (an array and a
function, a marker count and a flag) and an apostrophe in a comment that ended the quoted program. The tuning
numbers (link weights, the pointer cap x3, a fifth of the budget, 10 lines a row, 200 characters a quote) sit where
they are used, so nobody sees them together.

## Acceptance

- The awk program lives in `.awk` file(s) beside the script, as `list-render.awk` does; no awk code inside shell
  quotes is left in `context-gather.sh` beyond the call. An apostrophe in a comment is harmless.
- Every tuning number is a named constant set in one block, each with its reason in a line.
- Behaviour unchanged: the output is byte-identical to before on the test fixtures and on this repo register
  (several tasks, with and without docs); the whole suite green on every target (host, LC_ALL=C, container, no
  HOME, gawk, mawk, standalone).

## Result (2026-12-16)

The program is `context-gather.awk`, run with `-f` after lib.sh's `_TASK_TEXT_AWK` (written to a temp file); the
shell keeps options, file lists and config. Apostrophes are plain now. The tuning numbers (word limits, template
count, per-task quotes, link and doc weights, cuts, pointer rows and budget, the user and rule expressions) are named
at the top of BEGIN, each with its reason; sort-key multipliers stay inline as an encoding, said so there. Verified
byte-identical against the old code on 41 extracts of this register (ids with and without docs, --max, --budget,
a topic, --words/--marker), and the suite green on host, LC_ALL=C, container, no HOME, gawk, mawk, standalone.
