---
title: "task — a context-collector agent for the context step: the user's own words on the topic, verbatim from every task, the binding rules in docs, related and rejected tasks, dependencies — a cited brief"
status: completed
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
| 1 | context | done | the field report; the decision's three points |
| 2 | requirements | skipped | the Decision section |
| 3 | assessment | done | read-tasks records give titles, tags, deps; bodies are grep work |
| 4 | poc | skipped | measured instead |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | one script, one awk pass; no agent by default |
| 7 | tests | done | context.test.sh, 29 cases; budget mutated red |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | task 1.8.0 |
| 10 | tech-debt | skipped | config keys for markers/docs deferred: flags cover it |
| 11 | reflection | done | do.md Work the step, scripts.md, task CLAUDE.md |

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

## Decision (2026-12-14, agreed with the user)

The measured ~110k tokens per run is not acceptable. Most of it went on an agent reading about 30 whole task
files, and nearly everything it needed can be found with grep. The approach:

1. **A script gathers.** `context-gather.sh <id|topic>` (name to be decided) prints a short extract with
   `file:line`:
   - the user's verbatim quotes, by the configured markers, that contain the topic's words;
   - the titles and statuses of related and rejected tasks;
   - the status of each dependency;
   - rule lines from the docs.
   It is read-only, and its params are data.
2. **No agent by default.** The main session reads the extract (a few KB) itself: cheaper, and nothing is lost
   in a hand-off. The agent is optional, for when the extract is too big to read in place.
3. **The script keeps its own budget.** It truncates and says so ("N more hits, narrow the topic: …"), never
   drops anything silently.

**The plugin's users (Claude sessions) must know the tools and the alternative paths.** The `context` step
and SKILL.md name the script first. They say when the optional agent is worth its cost, and how to narrow the
topic when the extract is truncated.

**Acceptance gets a number.** A brief for one task stays under about 15k tokens in total, measured on this
repo's own backlog. The ~110k figure is the baseline it is measured against.

## Implementation

- `context-gather.sh <tasksDir> <prefix> <id|topic>`: read-only, params as data. Words from the task's title and
  tags (or the topic, or `--words`), stop words dropped, at most 8. Sections, each with `file:line`: the user's
  words (a marker line holding the words; `--marker` replaces the defaults), related tasks (shared words or tags, or
  a mention of the task; rejected flagged as a decision), dependencies (`deps:`/`depends-on:` and ids on a wait line;
  another tracker's id is "state unknown"), rule lines in `docs/` (`--docs`). Per-section `--max` and a whole
  `--budget` (12000 bytes), each saying what it cut and suggesting narrower `--words`.
- Cyrillic (Russian, Ukrainian) is case-folded by byte pairs, since `LC_ALL=C` tolower is ASCII only; word length
  counts characters.
- The `context` step: `commands/do.md` (*Work the step*) names the script first, then the alternatives cheapest
  first (narrow, topic, markers, a subagent only when the extract is still too big). The step definitions belong to
  each project's or user's workflow, so the plugin's rule lives in `do.md`.
- **Measured on this repo's backlog (191 tasks):** extract 0.3–3.7 KB, median 2 KB, at most ~1k tokens, 0.2 s each.
  Baseline: ~110k tokens per agent run. Target: under 15k.
- Not done: config keys for markers and the docs root. The flags cover it; add keys if a project wants them fixed.
- Tests: `context.test.sh` (29). Green on the host, under `LC_ALL=C`, and in the task-test container (busybox
  found two portability bugs: a byte range in a regex bracket and an escaped bracket in a bracket expression).

## Current State

Completed 2026-12-15 (task 1.8.0).
