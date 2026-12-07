---
title: "process-lifecycle: a request for someone outside the team carries only what they need — an `ask:` text, no internal digest"
status: proposed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:36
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

Found in a trial run: a team's client-facing process (an iteration cycle over ~30 artifacts, a client gate) written as
process-lifecycle 0.11 definitions in a local, uncommitted sandbox and driven through two iterations.

`request` for `client-decision` (an approval `by: client`) printed the step's body, which is an
instruction for the team ("record them in client-inputs, or redo the leftmost affected step"), and the
`covers` digest: internal step ids and child runs. Neither belongs in a message to a client.

## Acceptance criteria

- A node may carry an `ask:` text: what the respondent is asked, in their terms. `request` prints it
  instead of the body and leaves out the internal digest; the respondent sees the question, the options,
  the default and how to answer.
- Without `ask:`, `request` behaves as today (a request within the team keeps its digest).
- `lint` knows the key (only on nodes that wait for someone); docs in the same change.

## Depends on

Nothing.

## Current State

Proposed 2026-12-07.
