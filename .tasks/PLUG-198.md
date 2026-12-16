---
title: "EPIC: context-recall — the context step's extract holds what binds the task, measured on real registers"
status: approved
type: epic
epic-name: context-recall
priority: high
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

## Goal

After PLUG-195 (task 1.10.0) context-gather finds 9 of 15 binding quotes of the user on one real register. Raise
that without growing the extract past ~3k tokens, and make every change measured, never reasoned about (task
`CLAUDE.md`, *context-gather's recall is measured*).

## Scope

1. a repeatable recall measurement (first: every other slice is judged by it)
2. noise that still costs room (hub tasks, bold-heading markers, close boilerplate)
3. pointers instead of dropped quotes (overflow, older quotes of a linked task)
4. the user's language: words in both languages as a rule of the context step
5. at the source: binding decisions lifted from tasks into `docs/` at reflection (needs the user's decision)

Measured by consumer sessions on their own registers (two so far, one with a very large knowledge base); their
cases never enter this repo.

## Success criteria

- each slice released only with a measurement that does not lose a case found before
- recall up on the consumer registers; extract within ~3k tokens

## Current State

2026-12-15, task 1.11.0: slices 1 (PLUG-199), 3 (PLUG-201), 6 (PLUG-204), 7 (PLUG-205) done, 2 (PLUG-200) in part.
Register 1: 9 + 1 via copy found → 10 found + 3 pointed of 15 (2 with no path). Register 2: 0 → 3
found + 5 pointed of 15 (the 7 left are bound by meaning to docs of a neighbouring subject, no path);
on a 50-case set, 4 found on 1.10.0 → 8 found + 22 pointed, 10 in the task's own file, 10 missed (8 no path).
Found = shown and read; pointed = a line named, not shown: whether readers open it is not measured. Sample: two
registers, cases chosen by their own sessions.
2026-12-16, pre-release review: PLUG-207 (eval id rule), PLUG-208 (awk in a file, constants), PLUG-209 (the
docs-manager conventions named), PLUG-210 (results told apart), PLUG-202 (the project's words, another language)
done; control runs on both registers identical to the run before.
Open: PLUG-200 rest (hubs, bold-heading lines), PLUG-203 (needs the user's decision), PLUG-206 (gawk 5.3 list bug).
