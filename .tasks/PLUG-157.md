---
title: "crew (committer=each-session): a file holding two sessions' lines can't be landed by either without a workaround"
status: completed
type: feature
priority: medium
tags: [crew-plugin]
created: 2026-11-24 23:58
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | land.sh each-session check; copy apply claims only written paths |
| 2 | requirements | skipped | the Decision section |
| 3 | assessment | done | apply already claimed written paths; the gap was 'already there' |
| 4 | poc | skipped | small |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | coordinator exempt from the each-session toucher rule; apply claims uncommitted already-there paths |
| 7 | tests | done | land.test.sh PLUG-157 case, copy.test.sh claim cases; each seen red by mutation |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | crew 2.8.0 |
| 10 | tech-debt | skipped | none |
| 11 | reflection | done | references land.md, copy-apply.md |

## Problem

Under `committer=each-session`, `land` lets a session commit only the paths it touched. Seen in practice on one doc
edited by two workers:

- Worker A's edit (made with Edit) recorded A as the toucher.
- Worker B's line reached the tree through `cp`/`apply`, which records no touch.
- B held the file, so A could not land it. B was not a toucher, so B could not land it.
- The coordinator was refused too ("touched by A, not you").
- `msg handoff` from A did not move the touch.
- `release --unchanged` refuses a dirty path.

B got through only by making a throwaway Edit to its own line, so that it counted as a toucher.

## Goal

A shared file with several sessions' lines can be landed by one of them, or by the coordinator, without a workaround.

## Options

- `apply` and `cp` into the tree record a touch for the session that ran them.
- A handoff moves the touch to the receiver.
- The coordinator may land any touched path.

## Acceptance

- The scenario above lands in one step by the holder or the coordinator, with both sessions' lines in the commit.

## Decision (2026-12-14, agreed with the user)

- **The coordinator may land any touched path**, whoever touched it. This alone unblocks the scenario.
- **`apply` records a touch** for the session that ran it, because a crew command can do that. A plain `cp`
  cannot be seen reliably: the hook sees only the Bash command line.
- **A handoff does not move the touch.** It is not needed once the two rules above hold.

## Implementation

- `land.sh`: under `committer=each-session`, the touched-by check skips the coordinator. Holds still apply: the
  coordinator was already allowed to land a holder's hand-off.
- `copy.sh` (`apply`): a path reported "already there" that is still uncommitted is claimed for the session that
  applied, like a written one. A committed path is not claimed, or a later edit by a peer would be credited to it.
- Tests: the task's scenario in `land.test.sh` (a file touched by s2 and held by s3: the holder is still refused,
  the coordinator lands both lines in one commit), and two claim cases in `copy.test.sh`. Each fix was removed
  once to see its test go red.
- Verified: all 26 crew suites green on the host and in the crew-test container.

## Current State

Completed 2026-12-15 (crew 2.8.0).
