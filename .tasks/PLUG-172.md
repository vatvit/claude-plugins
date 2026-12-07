---
title: "process-lifecycle: a request for someone outside the team carries only what they need — an `ask:` text, no internal digest"
status: completed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-07 08:36
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | |
| 2 | requirements | done | |
| 3 | assessment | done | |
| 4 | poc | skipped | |
| 5 | domain-lens | skipped | |
| 6 | architecture | done | |
| 7 | tests | done | |
| 8 | subtasks | skipped | |
| 9 | implementation | done | |
| 10 | tech-debt | done | |
| 11 | reflection | done | |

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

## Decisions

1. `ask:` is one line, like every key; the node's text stays the team's instruction.
2. With `ask:`, `request` prints the header (step, process, run: an answer file is matched by it), `For:`, the
   ask line, then the options, default and how to answer. Left out: the run's inputs (`Context:`), the
   node's text and an approval's `covers` digest.
3. lint code `ask`: only on a question or an approval.

## Progress

- 2026-12-07: people.test.sh A1–A3 red first (5 checks), then the change; 2 mutations, each seen red.
  Sandbox: the client gate's request now reads as a message to the client. Host and bash:5 green.

## Result

process-lifecycle 0.13.0: an `ask:` line on a question or approval is what `request` sends an outside
respondent, without the run's inputs, the node's text or the approval's digest; lint code `ask`. Host and
bash:5 green, mutate 83/83 killed.

## Current State

Completed and committed as 0.13.0.
