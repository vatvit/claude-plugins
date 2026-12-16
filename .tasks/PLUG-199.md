---
title: "context-recall 1 — context-eval.sh: recall of the context extract measured against a project's own golden cases"
status: completed
type: feature
epic: context-recall
priority: high
tags: ["task-plugin"]
related: [PLUG-195]
created: 2026-12-15 14:01
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-195 manual runs |
| 2 | requirements | done | Acceptance above |
| 3 | assessment | skipped | new script |
| 4 | poc | skipped | none risky |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | runs context-gather per case; awk finds section and file:line |
| 7 | tests | done | eval.test.sh 26 cases, seen red; mutations red |
| 8 | subtasks | skipped | one script |
| 9 | implementation | done | context-eval.sh; consumer check: identical to the manual run, 15 of 15 cases |
| 10 | tech-debt | done | none |
| 11 | reflection | done | task CLAUDE.md measured-recall rule names the script; scripts.md |

## Why

Each PLUG-195 variant was measured by hand in a consumer session: slow, and the only guard against a reasoned-about
change that loses quotes (variant 2b halved recall). A script makes the measurement a minute's work.

## Acceptance

- `context-eval.sh <tasksDir> <prefix> <cases-file> [context-gather options]` runs context-gather per case and
  prints found / missed per case, the section it was found in, extract bytes, and `found N of M`.
- Case file: one case a line, `<id><TAB><phrase that must appear>[<TAB>note]`; comments with `#`. It lives in
  the consumer project (never in this repo); a synthetic one ships in the tests.
- Read-only; exit 0 on any result, 2 on a bad case file. A `--baseline FILE` compares with an earlier run and
  names each case lost or gained.
- Tests per the plugin rules (host, container, gawk/mawk, no HOME, standalone).

## Result (2026-12-15)

`context-eval.sh` plus `eval.test.sh` (26 cases; host, `LC_ALL=C`, container, no HOME, gawk, mawk, standalone).
First consumer run agrees with the manual measurement case for case and byte for byte (9 honest + 1 through a
copy, told apart by the `at` column). A second consumer's baseline is 0 of 15: its misses are linking gaps and
quotes in docs (PLUG-204, PLUG-205). Fixed on review: the run file is removed by the EXIT trap, and `mktemp`
takes an explicit template, since macOS ignores `TMPDIR` without one. Released together with the epic's next
slice, not alone.

## Current State

Implemented and verified; waiting for the release with the next slice.

## Addendum (2026-12-15, after a 50-case set)

A wider set on the second register showed two gaps: a quote in the task's own file counted as missed, and
`--baseline` named only a lost "found", so pointed → missed went unseen. Now a case only in the own file is "own"
with its line; the baseline ranks found > pointed > missed both ways; a pointer row's parts are each read with
their label, and the line holding the phrase is credited before a wrapped one above it (one `has()` for both).
36 cases. In task 1.11.0.
