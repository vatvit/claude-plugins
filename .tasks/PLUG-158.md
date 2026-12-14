---
title: "crew copy apply drops a mode-only change (chmod +x) as \"already there\""
status: completed-progress
type: bugfix
priority: medium
tags: [crew-plugin]
created: 2026-11-30 08:57
---

## Problem

A worker fixed a script that lacked the exec bit (`100644` → `100755`, content unchanged) in a crew copy. `crew copy
apply` reported the file as "already there" and did not carry the mode over, so the main tree kept `100644`. The worker
had to `chmod +x` in the main tree by hand.

Seen in practice: an unattended night run failed at once with "Permission denied" (exit 126) because the script was not
executable, which is exactly the fix `apply` silently dropped.

## Scope

1. Reproduce in a fixture repo: a copy whose only change is a mode change. `apply` must carry it over, or refuse loudly.
2. `apply` compares the mode as well as the content (e.g. `git diff --summary` / the index mode) and reports a
   mode-only change as a change.
3. A test, seen red first.

Done when a mode-only change in a copy reaches the main tree through `apply`, and "already there" is printed only when
the content and the mode both match.

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | copy.sh: resolve3 compares content only; cp onto an existing file keeps the target's mode |
| 2 | requirements | skipped | the task's Scope |
| 3 | assessment | done | same loss in rebase, and copy remove (copy_verdicts) deleted an unlanded chmod |
| 4 | poc | skipped | small |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | one 3-way rule for the bit (x_want) + set_x after every write; new result `mode` |
| 7 | tests | done | copy.test.sh PLUG-158 section: 15 checks; apply, rebase, undo and remove each seen red |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | crew 2.7.1, cffe7bf |
| 10 | tech-debt | skipped | none |
| 11 | reflection | done | crew CLAUDE.md design rule |

## Implementation

- `crew/scripts/copy.sh` adds `x_at` (the bit in a commit), `x_of` (the bit on disk), `x_want` (the copy's bit when
  the copy changed it against its base, else the tree's) and `set_x`.
- `apply`: a content-equal file whose bit differs becomes `mode`, counted as taken. The bit is set after every
  write, and `undo_writes` restores the old one.
- `rebase`: the wanted bit is computed before the checkout and set after it, so a mode-only change survives.
- `copy_verdicts` and `copy_landed_in` compare the bit, so `copy remove` refuses a copy whose only change is an
  unlanded `chmod`. This was found during the work: the same loss, one step later.
- Verified: all 26 crew suites green on the host and in the crew-test container. The copy suite also passes from a
  standalone copy.

## Current State

Completed 2026-12-14 in cffe7bf.
