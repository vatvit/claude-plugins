---
title: "process-lifecycle: `status` keeps its columns when an answer is long"
status: completed
priority: low
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:36
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | |
| 2 | requirements | done | |
| 3 | assessment | done | |
| 4 | poc | skipped | |
| 5 | domain-lens | skipped | |
| 6 | architecture | done | |
| 7 | tests | done | |
| 8 | subtasks | skipped | |
| 9 | implementation | done | |
| 10 | tech-debt | done | |
| 11 | reflection | done | |

## Description

Found in a trial run: a team's client-facing process (an iteration cycle over ~30 artifacts, a client gate) written as
process-lifecycle 0.11 definitions in a local, uncommitted sandbox and driven through two iterations.

`status` prints a step's state as `answer:<value>` in a 16-wide column; a long answer (a sentence from
team A) pushes the step id and kind out of line.

## Acceptance criteria

- The state column is cut to its width with an ASCII marker (`...`); the full value stays in the log and
  in `next`.
- ASCII only, per the plugin invariant.

## Depends on

Nothing.

## Decisions

1. `fit()` in graph.awk pads and cuts the state column by letters, not bytes: a value may be any text (a
   team's answers are often not English), so a Cyrillic answer keeps the column and a cut never lands inside
   a letter. The layout itself stays ASCII (`...`).
2. run.awk runs under `LC_ALL=C`, where a UTF-8 letter is a lead byte plus continuation bytes on every awk.
   macOS awk and busybox awk count bytes in any locale, so a mutation dropping `LC_ALL=C` survives on both
   test targets; it guards gawk, which counts letters in a UTF-8 locale. Not in mutate.sh for that reason.

## Progress

- 2026-12-07: run.test.sh R31 (4 checks) seen red on the committed code, then green; 3 mutations, each seen
  red. Host and bash:5 green.
- 2026-12-07: mutate 92/92 killed.

## Result

process-lifecycle 0.15.0: `status` cuts a value longer than its 16-letter column with `...` and pads by
letters, never inside a UTF-8 letter (`fit()` in graph.awk, run.awk under `LC_ALL=C`). run.test.sh R31,
3 new mutations; host and bash:5 green, mutate 92/92 killed.

## Current State

Completed and committed as 0.15.0.
