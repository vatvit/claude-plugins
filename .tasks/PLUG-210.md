---
title: "context-recall 12 — context results told honestly: shown apart from pointed, the cost per run"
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
| 3 | assessment | done | claims summed shown and pointed |
| 4 | poc | skipped | direct |
| 5 | domain-lens | skipped | none |
| 6 | architecture | skipped | docs only |
| 7 | tests | skipped | docs only; context-eval results unchanged |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | do.md, README, scripts.md, context-eval usage, epic state |
| 10 | tech-debt | done | none |
| 11 | reflection | done | see Result |

## Why

Found on the pre-release review of the epic. "Reached" adds a quote shown in the extract to a quote only pointed to;
whether a reader opens the pointed lines was never measured, so "30 of 50" is a ceiling, not a fact. The step also
grew from up to ~3k to up to ~3.2k tokens a run. The measurement came from two registers, with golden cases chosen
by sessions of those projects: a small sample.

## Acceptance

- `do.md`, the README line and the epic tasks give shown and pointed apart, never only their sum, and say that
  pointed counts a line named, not a line read.
- `do.md` states the cost per run as measured and the size of the sample it rests on.
- `context-eval.sh` tally keeps shown, pointed and own apart (it does) and its usage line says what pointed means.

## Result (2026-12-16)

`do.md` gives each register's shown, pointed, own and missed apart, says a pointer names a line and does not show
it, states the measured cost (at most 12.9 KB, about 3k tokens) and that the sample is two registers with cases
chosen by their own sessions. The root README says the eval measures quotes shown and those only pointed to;
`context-eval.sh` usage and `scripts.md` define each result and say the sum of found and pointed is a ceiling.
The epic state no longer adds them up. In task 1.11.0.
