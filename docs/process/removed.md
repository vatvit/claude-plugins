---
title: process-lifecycle — removed, and what outlives it
description: Why the process-lifecycle plugin was removed (no consumer; a process cannot be imposed on another team), the lessons and ideas worth keeping, and how to get the code back (PLUG-188).
---

# process-lifecycle — removed, and what outlives it

The plugin wrote any process down as a graph of question, action and approval steps that Claude could
drive, nested into sub-processes, each step on a ladder from human to script. It shipped up to 0.15.0
(epic PLUG-159) and was removed on 2026-12-14 (PLUG-188).

## Why

- **No consumer in this form.** Nobody runs a process through it, the author included.
- **A process cannot be imposed on another team.** Seeing a second team's real process showed that two
  teams' processes can differ completely, and neither has a say in the other's. A design in which a
  cross-team hand-over works only when both teams run the plugin (PLUG-179, proposed points) is dead on
  arrival.
- What a different consumer would look like is unknown, so nothing replaces it yet.

## What outlives the plugin

**Think between teams, build from one team.** What two teams share is a *contract*: what is handed over,
in which form, what "ready" means. It is an agreement between people, written as a document, never code;
each team keeps its own process behind it (in DDD terms, a published language between bounded
contexts). A tool can only serve one's own side: what was sent, which version, whether a receipt came,
what arrived. The test for every rule: does it still work when the other side does nothing, or does it
its own way? If not, it belongs in the contract, not in a tool.

**The one-sided core of the hand-over draft** (PLUG-179, the points agreed before the removal):
- transport is free; a tool never carries a package, a person does, or Claude with an approved tool;
- every package is versioned by the team's convention, and every file also gets a content hash;
- a receipt comes in any form; *confirmed*, or *confirmed and verified* when it names the version or
  hashes; a mismatch is a discrepancy; a receipt is not acceptance;
- each team keeps its own registers of outgoing and incoming, one writer each; a row of outgoing *is* the
  manifest; a question is a row too;
- `input/` and `output/` per counterpart, nothing overwritten: an old version moves to `archive/` with its
  date and hash prefix in the name;
- an artifact is its source plus its name, not its file name;
- the folder layout is each team's own;
- a package sent and not confirmed stays visible, with its age.

**The automation ladder** of a step: L0 human · L1 AI assists · L2 AI does, human approves · L3 AI does,
human samples · L4 script. A step moves up or down on run data, not opinion. Every AI step is approved by
a human somewhere: on itself, later, or higher up.

**Lessons from describing real processes:**
- Re-work is driven by new information, not a schedule: redo the earliest affected artifact and review
  everything built on it.
- Write dependencies in one place; a second copy of the order drifts.
- Address by id, never by a number in a name.
- Pin the definition a run uses; it changes under live work.
- Write each step's result down at once; context compaction loses it otherwise.
- Keep connector limits out of the process; they change weekly.
- A judgement hidden in a condition ("worth a README line") should be an explicit question, so it can be
  seen and approved.

**Found about this repo while writing its plugin release down as a process**, still open:
- the release commit-message convention is written nowhere and has two forms in `git log`;
- the standalone "Prove it" test (root `CLAUDE.md`) is automated in `task` only;
- the version bump is two hand edits that must agree (`check-descriptions.sh` catches it afterwards);
- trigger-phrase overlap between skills is checked by reading, though an exact-phrase check is scriptable.

## Getting the code back

The last version is under the tag `process-lifecycle-0.15.0`, together with the vision, the hand-over
draft and the paper prototype that lived in this folder:

```
git show process-lifecycle-0.15.0:docs/process/vision.md
git archive process-lifecycle-0.15.0 process-lifecycle | tar -x -C /tmp/pl
```

The tasks stay in `.tasks/` as history: the epic PLUG-159 and its sub-tasks, PLUG-176…179 (local working
notes since PLUG-197; their published versions are in the git history).
