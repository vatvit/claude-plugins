---
title: "Skill size warnings: find what the warning measures, fix it only where it pays"
status: proposed
type: refactor
priority: medium
tags: ["quality", "task-plugin", "crew-plugin", "docs-manager-plugin", "kickoff-plugin"]
created: 2026-11-13 18:02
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

The user sees Claude Code warnings that the `task` plugin, and some others, have a skill that is
"too big". Optimise (move logic to scripts) or split, **only where that actually makes sense**: a
change that only silences a warning, or that costs activation accuracy, is not worth it.

## Measured at creation (2026-11-13)

| Skill | SKILL.md lines | SKILL.md bytes | `description:` chars |
|-------|---------------:|---------------:|---------------------:|
| docs-manager | 227 | 15235 | **2981** |
| crew | 124 | 10128 | **1947** |
| kickoff | 160 | 13879 | **1266** |
| task | 120 | 7009 | **1104** |
| delay | 120 | 8549 | 904 |
| task-roadmap | 66 | 3119 | 408 |
| session-storage | 51 | 2092 | 317 |

**Hypothesis (not yet confirmed):** the warning is about the **skill `description`**, not the
body. Exactly the four skills over **1024 characters** (the Agent Skills limit for `description`)
match "task and some others"; delay, task-roadmap and session-storage are under it. In the
session's own skill listing, crew, docs-manager and kickoff descriptions already show cut off with
"…", so their trailing trigger phrases may never reach the model. The task SKILL.md body is
small already (120 lines, every command in its own `commands/*.md`, loaded only when run), so
moving its body to scripts would gain little.

If the hypothesis holds, **scripts do not help**: the fix is in the descriptions.

## Options (decide at architecture)

1. **Tighten descriptions** to ≤1024 chars: keep the capability sentence and the most
   distinctive trigger phrases; drop near-synonyms. Risk: a dropped phrase was the one that
   activated the skill; root `CLAUDE.md` *Changing an Existing Plugin* step 3 says every new
   capability adds trigger phrases, which is how they grew.
2. **Split a skill into several skills inside one plugin**, each with its own short description,
   where the plugin really holds separate capabilities. Candidates: docs-manager (docs index /
   diagrams and ERDs / external reference material and Google Drive), crew (coordination vs
   slots vs copies?). task and kickoff look like one capability each → option 1 only.
   Cost: more files; check trigger-word disjointness again (root `CLAUDE.md`).
3. **Body size**, only if the warning turns out to measure it: move lookup material out of
   SKILL.md into `references/` (task already does this; docs-manager and kickoff at 227/160
   lines are the candidates).

Either way: add a description-length check to `scripts/check-descriptions.sh` (or beside it) so
it cannot regrow, and amend root `CLAUDE.md` step 3 so "add trigger phrases" comes with "stay
under the limit".

## Open questions

1. **The exact warning text and where it shows** (`/doctor`, `/plugin`, session start?). Confirms
   or kills the hypothesis before anything else. Ask the user, or reproduce.
2. Is 1024 the limit Claude Code enforces, or is there a separate budget for the whole skill
   listing (sum of all descriptions)? The latter would argue for shorter descriptions everywhere.

## Acceptance criteria (draft)

- The warning no longer appears for any plugin in this repo.
- Each changed skill still activates on its key phrases (spot-check a sample per skill).
- A release check fails when a skill description goes over the limit.
- Per changed plugin: version bump and sync per root `CLAUDE.md` *Changing an Existing Plugin*.

## Parallel work

Per-plugin slices touch disjoint files and can run in parallel once the limit and the approach are
decided (one shared decision first; split at the Subtasks step).

## Blocked (2026-11-13)

**Blocked until the warning is seen again.** The user saw it earlier but cannot find it now, so
the hypothesis above (description over 1024 chars) is unconfirmed.

To unblock — **re-validate and attach proofs**:
1. Reproduce the warning (check session start, `/plugin`, `/doctor`, `claude plugin validate`).
2. Save the exact text and where it appeared into `PLUG-139/` (artifacts folder: a screenshot or a
   pasted copy), with the Claude Code version (`claude --version`) and the date.
3. Record which skills it names and what it measures; confirm or kill the hypothesis in a new
   section here, linking the proof files.
4. Re-measure the table above (the sizes may have changed by then).
Only then move back to `proposed`/`approved`. If the warning cannot be reproduced at all, reject.

## Unblocked (2026-12-14)

No screenshot of the warning was needed: the harm shows directly in the skill listing that Claude Code puts
into a session's context. The proof was seen there on 2026-12-14 and is recorded in this section instead of an
artifact.

- **The listing cuts long descriptions with "…".** The crew, docs-manager, kickoff and remote-docs
  descriptions show cut; task and the shorter ones show in full. The trigger phrases after the cut never
  reach the model. remote-docs, for example, is cut right after "WRITE GUARD".
- **The cut sits at about 1260 characters, not 1024.** Description lengths on 2026-12-14: remote-docs 2660,
  docs-manager 2557, crew 2037, kickoff 1266 (cut), task 1257 (shown whole), delay 904, task-roadmap 408,
  session-storage 317. The exact limit is to be pinned at the start of the work: it lies between 1257 and 1266
  in this listing, and it may differ by Claude Code version.
- The hypothesis holds in substance: the fix is in the descriptions, not the bodies.

Decided with the user: back to `proposed`; aim for each description under ~1200 characters with the most distinctive
triggers first. Option 2 (split) stays open for docs-manager and remote-docs, which are over twice the limit.
