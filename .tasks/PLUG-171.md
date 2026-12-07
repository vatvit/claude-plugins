---
title: "process-lifecycle: iteration — redo reaches through a call, and a rework outcome or a changed watched file waits for the user to pick where rework starts"
status: completed
priority: high
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:35
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | run.awk apply/reset/settle/runstate; process.sh redo/set/versions; run.md Stale steps, Child runs |
| 2 | requirements | done | Acceptance criteria above |
| 3 | assessment | done | all derivable from the log: reopen and reviewed are new rows, no new state file |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | Decisions below |
| 7 | tests | done | iteration.test.sh I0–I12, red first; 12 mutations |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | process-lifecycle 0.12.0 |
| 10 | tech-debt | done | none taken; see Known issues |
| 11 | reflection | done | format.md, run.md, SKILL, README, root vocabulary |

## Description

Found in a trial run: a team's client-facing process (an iteration cycle over ~30 artifacts, a client gate) written as
process-lifecycle 0.11 definitions in a local, uncommitted sandbox and driven through two iterations.

Re-work is driven by new information (vision, *Lessons*): find the area of change, redo the earliest
affected artifact, review everything built on it. The trial showed three places where that breaks:

1. **`redo` inside a child run does not reach the parent.** `redo <run>.business use-cases` resets the
   child, but the parent still counts its `business` call done: nothing to the right goes stale and the
   parent stays `complete`.
2. **`redo` of a call step restarts the child from scratch** (generation `.g2`): vision and roles are
   worked again although only use-cases and what follows were affected.
3. **A rework outcome ends the run.** `client-decision = changes` on the last approval leaves the run
   `complete`, though the work is not finished; run.md says "ask which step to redo", but nothing shows
   the run is waiting for that choice.
4. **A changed file input makes every reader stale.** One new row in a client-inputs register (affecting
   4 of ~30 artifacts) made the whole process stale from its first step. The area of change is a
   judgement, not a checksum.

## Acceptance criteria

- `redo <child run> <step>` resets the step in the child, makes the parent's call step running again and
  everything built on it in the parent stale (up the whole chain of parents). The child is resumed, not
  restarted: a new generation is not started.
- An approval may name outcomes that mean another iteration. Recording one leaves the run in a state that
  is neither complete nor running-with-a-ready-step: `next`, `status` and `waits user` say it waits for the
  user to choose where rework starts (`redo <step>`), or to close it.
- A file input may be declared as reviewed rather than read: when it changes, nothing goes stale by itself;
  the run waits for the user to choose where rework starts (`redo`), or to accept the change as needing none.
- Old runs and definitions behave as before (both are opt-in); `lint` validates the new keys; docs
  (format.md, run.md, SKILL, README) in the same change.

## Decisions

Decided here (autonomous run; the user may revisit). Both slices went into one release, 0.12.0.
1. **Redo through a call is derived, then logged.** A finished call/map whose child run is running,
   escalated or in rework again is *reopened*: settle logs `reopen` with the reason; the step keeps its
   child runs (no new generation) and everything below it is redone. `redo` and `set` settle every parent
   up the chain at once (`settle_up`). `redo` of the call step itself still starts a new generation.
2. **`rework: <outcomes>` on an approval.** Such an outcome is the state `rework:<value>`: not finished,
   so what needs it waits; the run state is `rework`; `next` and `waits user` say to choose where rework
   starts, listing what the approval covers. A reset above it clears it; recording another outcome ends it.
3. **`review: [inputs]` in the frontmatter.** A new value or file version of such an input makes nothing
   stale; the change waits (run `rework`) until a `reset` or `reopen` row, or `reviewed <run> <input>
   [reason]`. A redo or set in a child run logs the parents' waiting changes `reviewed` with where rework
   started (found in the sandbox replay: the parent's call had not finished, so nothing reopened it).
4. **A child run checks no file inputs**; its parent does. Otherwise a child of an old round would mark
   itself stale and reopen its parent behind a reviewed input.

## Depends on

Nothing.

## Progress

- 2026-12-07: iteration.test.sh I0–I11 red first, then implementation; the sandbox replay found the
  case behind decision 3's last sentence, added as I12 (red first). Host and bash:5 green.
- 2026-12-07: mutate.sh hung on the "parent done before kids" mutant: `settle` in run.awk went done →
  reopen → done forever, and its output array ate the machine's memory. Guard: a node reopens at most
  once per settle, so settle ends even on a run that contradicts itself. Checked on that mutant by hand
  under a time limit: it now ends, 11 checks red.
- 2026-12-07: mutate: 78 killed; "redo leaves the review" survived (a redo in the run itself clearing a
  pending review was untested: the child-run path also logs `reviewed`), so I13 added, seen red on that
  mutant; two old mutations retargeted from `changed(...)` to `fresh(...)`.

## Known issues

- `runs` derives a state without settling, so a file changed since the last look shows up only after
  `next` / `status` / `waits` on that run. Same as before for stale steps.

## Result

process-lifecycle 0.12.0: a redo inside a child run reopens the parents' call/map and resumes the child; a
`rework:` outcome of an approval and a changed `review:` input wait for the user to choose where rework
starts (`redo`, here or in a child run, or `reviewed`); child runs check no file inputs. iteration.test.sh
I0–I13, 12 new mutations; host and bash:5 green, mutate 81/81 killed.

## Current State

Completed and committed as 0.12.0. Next: PLUG-172, 173, 174.
