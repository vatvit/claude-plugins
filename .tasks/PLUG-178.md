---
title: "process-lifecycle: a document (Claude Artifact) on splitting a client-facing process between two teams, with a BPMN swimlane diagram"
status: proposed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 14:22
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

## Description

How a client-facing process (not named here: the repo is public), already on process-lifecycle in the local
sandbox, may be split between two teams: the first does the early documents (project profile, client
inputs, data samples, interviews, vision) and some new ones, the second the rest. The focus is how the
process differs once it is split: hand-offs, who waits for whom, what one team's change does to the other's
work, who approves what.

Starting point: the answer given in the session where this task was created (two libraries; cut by
artifacts, not by processes; the contract is one team's outputs and the other's inputs; ownership of the
module questions; approvals and roles per team).

Decided by the user: team 1 runs its process again and again, once per client, and only some clients go on
to team 2. So two independent runs, not one end to end:
- team 1's run per client ends with a gate "hand over to team 2: yes / no / not yet" (a funnel);
- the hand-off is the result of that run: its documents become file inputs of a new team 2 run, declared
  `review:` there, so team 1 may still correct them and team 2 chooses whether to rework;
- what team 2 needs from team 1 is a question `from:` team 1 (`request`, `waits`), not a reach into its run.

A working idea from the user, not a settled choice: the teams talk through the team's existing External
Questions log, the same one used for the client. Compare it at requirements with the plugin's own channel
(`request` + the exchange folder) and pick one with the user. What that log is today: a living sheet per project, one row per question (ID Q-NNN, Date,
From, To = the recipient, Question, Why We Ask, Context, Priority, Status, Answer), owned by the team B
manager; nothing deleted, a closed row unchanged, a reopened one gets its answer appended with a dated
author; open points in documents are marked `[TBD / Q-NNN]`; the next batch is drafted on request; answers
become new client inputs. "External" means outside the team, so each team is external to the other:
- a step waiting for the other team is a `question` with `from:` that team; `request` gives the row's text;
  the answer is recorded with `--via` naming the log and the row; `waits <team>` lists what is open;
- an answer that changes team 1's documents is a `redo` in team 1's run (a finished run reopens); team 2
  sees the changed file through `review:`.
Candidate plugin gaps to judge after the sandbox try: the plugin cannot read such a sheet (the exchange
folder is files only), so Claude reads the answer and records it; and a step is not tied to its Q-NNN row.
Not in the plugin yet: anything linking the two runs (a hand-off step that starts another library's process
with these outputs; a pointer back to the source run). Decide after the sandbox try whether it is a task.

## Acceptance criteria

- A Claude Doc (Claude Artifact) in the user's claude.ai account, made with the Claude Docs tools, in
  Ukrainian (decided by the user); the user confirms before it is created.
- Nothing of it is committed: its working files, if any, live in the gitignored sandbox, since it names
  the team and its process; only this neutral task is committed.
- Examples come from real runs in the sandbox, not typed by hand.
- A BPMN diagram with swimlanes, one lane per team (and the client, team A, the team B manager where they
  act), showing the hand-offs and the client gate; whatever the Docs diagram support allows, checked to
  render in the artifact.
- A before / after comparison: one team vs two.
- The split is tried in the sandbox (both libraries, lint clean, a run through one iteration) before it is
  described.

## Depends on

- PLUG-171 (0.12 iteration) committed.
