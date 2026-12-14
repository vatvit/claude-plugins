---
title: "crew: a --group suite slot and a --group gpu slot start side by side; the queue does not keep different groups apart"
status: completed
type: feature
priority: medium
tags: [crew-plugin]
created: 2026-11-24 23:58
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | --group is already a mutex: one running slot per group (PLUG-090) |
| 2 | requirements | skipped | the task's Goal |
| 3 | assessment | done | one shared group gives the exclusion today; slot list shows --why |
| 4 | poc | skipped | none |
| 5 | domain-lens | done | a group names a conflict, not a job |
| 6 | architecture | done | no exclusion table; documentation first, agreed with the user 2026-12-14 |
| 7 | tests | skipped | no code; group mutex covered by the PLUG-090 suites |
| 8 | subtasks | skipped | none |
| 9 | implementation | done | references/slots.md, crew 2.7.2 |
| 10 | tech-debt | skipped | none |
| 11 | reflection | done | the rule lives in slots.md |

## Problem

A project rule says a `--group suite` run (a full test suite) and a `--group gpu` run (a GPU job) must never run at
the same time: together they produce false test failures. The slot queue keeps runs apart only within one group. Seen
twice in one evening: a gpu slot booked while a suite slot was running started RUNNING in the same minute. The booker
had to notice it, kill the job and cancel the slot.

## Goal

A project can declare groups that exclude each other (e.g. `suite` ⟂ `gpu`). A slot of one waits while a slot of the
other runs, and `slot list` says why it waits.

## Acceptance

- With `suite` ⟂ `gpu` configured, booking a gpu slot during a running suite slot queues it, and it starts when the
  suite slot ends. The reverse holds too.
- Without the setting, behaviour is unchanged.

## Decision (2026-12-14)

No new feature. `--group` is already a mutex, and the two runs collided because they were booked in two
different groups. Book both in **one** group named for the conflict (`--group gpu-or-suite`), and tell them
apart with `--why`, which `slot list` shows. `crew/skills/crew/references/slots.md` now says this. A table of
groups that exclude each other is built only if one shared group turns out not to be enough; that would be a
new task.

## Current State

Completed 2026-12-14: documentation in crew 2.7.2.
