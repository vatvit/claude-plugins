---
title: "task: context-gather drops words common to most tasks (plugin and tag names), so the user's words section is on topic"
status: completed
type: improvement
priority: medium
tags: ["task-plugin"]
created: 2026-12-15 07:24
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-190 context-gather; the 2026-12-15 run |
| 2 | requirements | done | per Acceptance Criteria; the "count as one word" option taken |
| 3 | assessment | done | measured: whole-file frequency counts the workflow table; titles and tags separate cleanly |
| 4 | poc | done | both options tried on this repo, see Implementation |
| 5 | domain-lens | skipped | no domain terms |
| 6 | architecture | done | mark_common + hits() in context-gather.sh |
| 7 | tests | done | context.test.sh C15-C15n, seen red; 6 mutations red |
| 8 | subtasks | skipped | one release |
| 9 | implementation | done | task 1.9.0 |
| 10 | tech-debt | done | none |
| 11 | reflection | done | do.md, scripts.md, plugin CLAUDE.md |

## Why

The first real run of `context-gather.sh` over the 7 open tasks of this repo (2026-12-15): dependencies, the REJECTED
flag and precedent tasks were right, but "the user's words" was mostly off topic. A plugin name in a title
("docs-manager") splits into `docs` + `manager`, words found in a large share of all tasks, so the same unrelated quote
appeared for 5 of the 7 tasks, and with `need = 2` those two words alone satisfy the match.

## Acceptance Criteria

- Words found in more than a set share of task files (document frequency, computed in the same pass) are dropped
  from the match, or count as one word together; the dropped words are printed, so Claude can re-add one with `--words`.
- A fixture where a common word pair used to pull in an unrelated quote: it no longer does; an on-topic quote still does.
- The measured size over this repo's tasks stays within today's budget (max ~3.7 KB).
- Host, `LC_ALL=C` and container green; task version bumped.

## Implementation (2026-12-15, task 1.9.0)

- A topic word in the titles or tags of more than 15% of the tasks (`--common PCT`) is common. All common words
  together count as **one** word in `hits()` and toward `need`, and are named on a line
  `common, together one word: … (--words to choose the words)`. Not applied under 10 tasks, to `--words`, or when
  every word is common. The "narrow it" hint drops the common words first.
- Measured on this repo (194 tasks): over whole files, `step`/`status`/`test`/`context` are in 89-100% (every
  file has the workflow table), so frequency is taken over titles and tags: `docs` 28%, `crew` 31%, `manager`
  21%, real topic words under 10%.
- Dropping the common words outright was tried first and rejected: it removed the off-topic PLUG-110:181 quote but
  also an on-topic one for PLUG-170 (`PLUG-065:28`, crew + copy). Counting as one keeps it and still drops the
  off-topic quotes for 152, 184 and 187. Largest extract over the open tasks: 2.3 KB (budget ~3.7 KB).
- Tests C15-C15n, seen red; mutations (each common counted, no small-register guard, common applied to --words,
  no all-common guard, need ignoring the common word, narrow hint) each red. Suite green on host, `LC_ALL=C`,
  container, no HOME, gawk, mawk, standalone.

## Current State

Completed in task 1.9.0.
