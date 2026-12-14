---
title: "crew (committer=each-session): a file holding two sessions' lines can't be landed by either without a workaround"
status: approved
type: feature
priority: medium
tags: [crew-plugin]
created: 2026-11-24 23:58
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
