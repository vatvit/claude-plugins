---
title: "process-lifecycle: working with other people — request text, answers with their source, an exchange folder, local contacts"
status: completed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 19:00
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | vision point 12; run.awk who/check/covers; process.sh record/waits; config helpers |
| 2 | requirements | done | Acceptance criteria + Decisions (three slices) |
| 3 | assessment | done | log keeps five columns (via goes in by); exchange known by its log row, no new state |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | run.awk request/kindof; process.sh cmd_request, import_answers, exchange_dir, cmd_contact |
| 7 | tests | done | people.test.sh Q1–Q4, V1–V4, X1–X7, C1–C5, each slice red first; 14 mutations killed |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | process-lifecycle 0.9.0, 0.10.0, 0.11.0 |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | run.md Other people; SKILL; README; plugin CLAUDE.md invariant; root vocabulary |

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

## Decisions

Decided here (autonomous run; the user may revisit). Three slices, one release each, in this order:
1. **Request and source.** `request <run> <step>` prints the text to send: process, run, step, what is
   asked (the step's text), options, default, and for an approval what it covers; then how to answer.
   `record … --by anna --via "mail 2026-12-06"` logs `anna via mail 2026-12-06` in the `by` column: the log
   keeps its five columns, so old runs read unchanged.
2. **Exchange folder.** `exchange` in `.process-lifecycle.json` (a local path, synced by anything).
   `request --exchange` writes `<exchange>/<run>/<step>.request.md` (the owner's file); a respondent writes
   `<exchange>/<run>/<step>.<who>.answer.md` with `value:` in its frontmatter. `next` and `waits` read
   answers, validate them as `record` does, and log them `by <who> via exchange <file>`. A file already in
   the log is never read again, so a later `redo` does not bring an old answer back; nothing is deleted.
3. **Contacts.** Markdown files, one `### <who>` section of `key: value` lines per person. Layers, narrowest
   first: the user's `${CLAUDE_CONFIG_DIR:-~/.claude}/process-lifecycle/contacts.md` (per account; skipped
   when HOME is not usable), then the files listed in `contacts` in `.process-lifecycle.json`, in order
   (project, team, company). Key by key, the first layer that sets it wins. `contact <who>` prints the
   merged keys and the layer each came from. Nothing writes a contacts file.

## Depends on

Nothing. Independent of PLUG-168 (different files except `process.sh` dispatch and `run.md`).

## Progress

- 2026-12-06 slice 1, process-lifecycle 0.9.0: `request <run> <step>` and `record --via`; people.test.sh
  Q1–Q4, V1–V4 (red first); 5 mutations killed; docs run.md *Other people*, SKILL, README.
- 2026-12-06 slice 2, process-lifecycle 0.10.0: exchange folder (`request --exchange`, answer files read
  by `next` / `request` / `waits`); X1–X7 (red first; X5 redo added when the re-read mutation survived);
  5 mutations killed. `waits` is no longer read-only: it settles each run and reads its answers.
- 2026-12-06 slice 3, process-lifecycle 0.11.0: `contact [who]`, layers user > `contacts` list in order;
  C1–C5 (red first); 4 mutations killed.

## Result

A step that waits for another person can reach them on any rung: `request` prints the text (L0), Claude
sends it through a tool on the user's approval, or `request --exchange` writes it to a synced folder where
the answer comes back as a file. Every answer is logged by the owner with who gave it and where it came
from. `contact` merges how to reach a person from the user's own file and the project's, team's and
company's layers, narrowest first. Green on the host, bash:5 and without HOME.

## Current State

Done 2026-12-06, committed as 0.11.0.
