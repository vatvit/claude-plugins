---
title: "context-recall 9 — context-eval finds the task file through task_canonical_id, as every other script"
status: completed
type: bug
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
| 3 | assessment | done | own_at in context-eval.sh |
| 4 | poc | skipped | direct |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | task_canonical_id from lib.sh |
| 7 | tests | done | E16d, E16e seen red |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | context-eval.sh |
| 10 | tech-debt | done | none |
| 11 | reflection | done | see Result |

## Why

Found on the pre-release review of the epic: `context-eval.sh` looks for the task file itself (`<id>.md`, then
`<prefix>-<id>.md`) to tell an "own" case, while the plugin resolves an id in one place, `task_canonical_id` in
`lib.sh`. A case written `7` or `TST-7` is not found as own: a second id rule in one plugin (DRY), and a wrong
result.

## Acceptance

- `context-eval.sh` sources `lib.sh` and resolves the case id with `task_canonical_id`; no own lookup of its own.
- A case id written `7`, `TST-7` and `TST-007` gives the same result; a test shows each, seen red first.

## Result (2026-12-16)

`context-eval.sh` sources `lib.sh` and resolves a case id with `task_canonical_id`, the plugin's one id rule; the
own lookup of `<id>.md` / `<prefix>-<id>.md` is gone. E16d/E16e (`6`, `TST-6`) were red before. In task 1.11.0.
