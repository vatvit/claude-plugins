---
title: "crew: `copy prove <name>` — prove a copy's uncommitted files are already on the shared branch before removing it"
status: proposed
type: feature
priority: medium
tags: ["crew-plugin"]
created: 2026-12-06 21:23
---

## Summary

`crew copy remove` refuses a stale copy that holds uncommitted files, as it should. The session then has to prove by hand that each file is already on the shared branch: its content matches the branch HEAD's blob, or a landed commit carries it. Sessions write a one-off script for this every time. A crew command should do it.

## Scope

- `crew copy prove <name>`: for each uncommitted path in the copy, report one of:
  - `same as HEAD` (blob equal);
  - `landed in <sha>` (the copy's change is already in the branch: the reverse patch applies to HEAD and the forward patch is refused as already applied);
  - `NOT on the branch` (the diff is shown).
- Exit 0 only when every file is on the branch. `copy remove` may then accept a `--proven` flag that runs the same check.
- Read-only: it never writes to the copy or to the shared tree.
- Params are data: the copy name must match an existing crew copy. Refuse anything else.

## Acceptance

- Fixture repo tests cover three copies: one identical to HEAD, one whose change already landed later, and one holding a change not on the branch. Only the first two pass.
- A mutant that treats "landed later" as "not on the branch" (or the reverse) goes red.

## Origin

A coordinator session removed 8 stale copies (86–110 commits behind, 158 uncommitted files) by proving each file with an ad-hoc script. One file had been changed again on the branch after its change landed, and needed the reverse/forward patch check.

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

## Current State

Filed; status proposed.
