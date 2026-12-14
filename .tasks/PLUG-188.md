---
title: "Remove the process-lifecycle plugin: no consumer; keep the lessons in docs, the code under a git tag"
status: in-progress
type: refactor
priority: medium
tags: ["process-lifecycle-plugin"]
related: [PLUG-179]
created: 2026-12-14 11:12
---

# PLUG-188

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | docs/process, README, CLAUDE.md, marketplace read |
| 2 | requirements | skipped | scope agreed in chat |
| 3 | assessment | skipped | removal only |
| 4 | poc | skipped | removal only |
| 5 | domain-lens | skipped | removal only |
| 6 | architecture | skipped | removal only |
| 7 | tests | done | acceptance checks below, no test code |
| 8 | subtasks | skipped | small |
| 9 | implementation | done | tag, record, removal |
| 10 | tech-debt | skipped | none |
| 11 | reflection | done | lessons in docs/process/removed.md |

## Why

The plugin has no consumer in its current form. A process cannot be imposed on another team, and two
teams' processes can differ completely, so the cross-team hand-over (PLUG-179) cannot rest on both teams
running process-lifecycle. What another consumer would look like is unknown. Decided with the user on
2026-12-14.

## Scope

- Tag the last commit that carries the plugin: `process-lifecycle-0.15.0`.
- One decision record in `docs/` (why removed, what outlives the plugin, how to get the code back);
  the rest of `docs/process/` goes, it is in the tag.
- Delete `process-lifecycle/`, its marketplace entry, its rows in root `CLAUDE.md` and `README.md`.
- Regenerate the docs indexes; `.tasks/_epic-index.json` if it names the plugin.
- PLUG-179 → rejected, with the reason.
- Delete the gitignored `sandbox/` (the user asked).
- Closed tasks PLUG-159…178 stay as history.

## Acceptance

- `bash scripts/check-descriptions.sh` passes.
- docs-manager link check passes; no link to a removed file.
- `grep -r process-lifecycle` outside `.tasks/` and the decision record finds nothing.
- `git show process-lifecycle-0.15.0:process-lifecycle/README.md` works.

## Current State

Implemented, not committed (waits for the user).
- Tag `process-lifecycle-0.15.0` (annotated, local, not pushed) on fea3bd9.
- `docs/process/removed.md` written; vision, hand-over, prototype and diagram removed; indexes regenerated.
- `process-lifecycle/`, its marketplace entry, CLAUDE.md row/tree line/trigger vocabulary, README row and section removed.
- PLUG-179 rejected. `sandbox/` deleted (untracked); the `sandbox/` line in `.gitignore` stays, it is generic.
- Checks: check-descriptions.sh ok (8 plugins); docs.sh: no broken links (two NO CARD on guide PDFs predate this);
  no `process-lifecycle` outside `.tasks/` and the record; the tag shows the plugin and docs.
Next: commit, then push the branch and the tag, on the user's word.
