---
title: "process-lifecycle: working with other people — request text, answers with their source, an exchange folder, local contacts"
status: proposed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 19:00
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

Agreed in [vision](../docs/process/vision.md), point 12. Today a step that waits for another person
(`by:` / `from:`) only says so; how the request reaches them and how the answer comes back is left to
the user. People may be outside the team or the company and use any tools, so delivery climbs a ladder:
L0 person to person always works, a tool the session has (mail, chat) next, an exchange folder at the top.

## Acceptance criteria

- A command prints a self-contained request for a waiting step: what is asked, the options, the default,
  and for an approval what it covers (the digest), fit to paste into any channel.
- `record` takes where an answer came from (e.g. `--via "mail 2026-12-06"`) and logs it; the run's log keeps
  one writer, its owner.
- An exchange folder (a local path in the config; synced by anything) holds request files written by the
  owner and answer files written by the respondent, one author per file. `next` / `waits` read answers
  found there, validate them like `record`, and log them with `--by` and the source.
- How to reach a person is local by default (a user-layer file, never in a definition, never committed by
  the plugin); team and company layers may be shared, and the narrower layer wins key by key
  (`user > project > team > company`).
- Scripts never touch the network: the skill tells Claude to send through a tool only after the user
  approves each sending, and to fall back to L0 (a drafted message the user sends).
- Without git or signatures, `by:` is a claim backed by the folder's permissions; the docs say so.

## Depends on

Nothing. Independent of PLUG-168 (different files except `process.sh` dispatch and `run.md`).

## Current State

Filed 2026-12-06. Not started.
