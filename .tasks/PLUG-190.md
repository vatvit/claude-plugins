---
title: "task — a context-collector agent for the context step: the user's own words on the topic, verbatim from every task, the binding rules in docs, related and rejected tasks, dependencies — a cited brief"
status: proposed
type: feature
priority: medium
tags: ["task-plugin"]
related: [PLUG-189]
created: 2026-12-14 21:00
---

# PLUG-190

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

## Why

Field report from a consumer project (2026-12-14). Claude started a feature from the previous task's context alone.
The user had said a day earlier, in another task, "focus not on X but on Y" (quoted verbatim there). The feature went
against that, was built, shown, and reverted.

The quote existed in the register. Nobody read it at the context step: the step reads the docs and the task, not
what the user said elsewhere. The project now has a local agent for this, but the agent is generic to any project on
the task plugin.

## Scope (draft)

- **Ship an agent definition with the task plugin**, read-only (Read, Grep, Glob, Bash). Name to be decided, e.g.
  `context-collector`.
- Input: a task id or a topic.
- It returns a brief of under about 600 words. Every claim is cited with file:line, and unknown is written as unknown:
  1. **plan fit**: the project's plan or epic, the current priorities, and a warning when the task goes against a
     stated user priority;
  2. **the user's own words, verbatim**: from every task, newest first, with contradictions marked;
  3. **binding rules** from docs, and the glossary Terms to use;
  4. **related, duplicate and rejected tasks** (a rejection is a decision);
  5. **dependencies** and their status, including other trackers' ids, never guessing their state;
  6. **open questions** that are genuinely the user's.
- **Config**: where the plan lives, which quote markers mark the user's words (`«»`, "the user, <date>:"), and the
  docs root.
- **The `context` step** of the task workflow names the agent as its first action.

## Notes

- A consumer measured the cost: one audit-sized run read about 30 task files, used about 110k subagent tokens and took
  about 4 minutes. A brief per task should be far smaller. Measure it.
