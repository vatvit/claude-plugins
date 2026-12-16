---
title: "context-recall 11 — context-gather names the docs-manager conventions it relies on"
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
| 3 | assessment | done | find patterns in context-gather.sh |
| 4 | poc | skipped | direct |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | DOCS_SKIP array, named in CLAUDE.md |
| 7 | tests | done | C5 docs-noise cases cover both patterns |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | context-gather.sh, task/CLAUDE.md |
| 10 | tech-debt | done | none |
| 11 | reflection | done | see Result |

## Why

Found on the pre-release review of the epic. The docs pass skips `_index.md` and `*.diagram.md`: these are
docs-manager conventions (generated index, diagram source) baked into the task plugin. Harmless without
docs-manager (no such files), but an unnamed coupling between plugins: a rename there silently brings noise back.

## Acceptance

- The task plugin CLAUDE.md names the conventions it reads and why, and that it degrades to nothing without them.
- The skip list is one named constant (with context-recall 10), not two patterns inline.

## Result (2026-12-16)

`DOCS_SKIP=('_index.md' '*.diagram.md')` in `context-gather.sh` builds the find exclusions; `task/CLAUDE.md` names
both conventions, why they are skipped, that nothing changes without docs-manager, and that a rename there must be
followed here. In task 1.11.0.
