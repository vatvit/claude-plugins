---
title: "task: /task list aborts under gawk 5.3 (list-render.awk: internal error fixtype, line 360)"
status: completed
type: bug
priority: high
tags: ["task-plugin"]
created: 2026-12-15 14:34
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | repro in the image under gawk 5.3.2 |
| 2 | requirements | done | Acceptance |
| 3 | assessment | done | minimal repro: an absent element passed to a function, then read |
| 4 | poc | skipped | repro was the proof |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | values, not elements; awk matrix in run.sh |
| 7 | tests | done | list-tasks PLUG-206 cases red under gawk, green after |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | list-render.awk, tags.sh, context-gather.awk; run.sh, Dockerfile, docs |
| 10 | tech-debt | done | other plugins not scanned: see Result |
| 11 | reflection | done | repo CLAUDE.md awk traps |

## Why

Found during PLUG-205 (2026-12-15): in the `task-test` container after `apk add gawk` (`awk` becomes GNU Awk 5.3.2),
`list-tasks.sh` exits 2 with `list-render.awk:360: fatal: internal error: file awk.h, line 2064: fixtype: expected
Node_val: got Node_var`, on a two-task register with an epic. `port.test.sh` T13b fails with it. With busybox awk and
on the host it passes. Every user whose `awk` is gawk 5.3 gets no `/task list`. Not caused by PLUG-205: the file is
unchanged since the last release.

## Acceptance

- Reproduced by a failing test run under gawk (the suite runs list-tasks under a gawk shim, as context does).
- Fixed in `list-render.awk` (likely a function local or a parameter used both as a scalar and an array, or a
  call with an uninitialised value gawk 5.3 trips on); the suite green under gawk, mawk, busybox and the host.
- The gawk/mawk shim runs become part of `run.sh` for every awk-heavy suite, so this cannot hide again.

## Result (2026-12-16)

Cause: gawk 5.3.2 aborts with `fixtype: expected Node_val: got Node_var` on reading an array element that an
earlier call created by passing it, absent, to a function. `sortkey` passed `V[id, "priority"]` to `prank`; in an
epic view the epic, with no priority, was keyed first, and the width pass then read the element. Reduced to
`function f(p){return p} BEGIN{f(A["x"]); if (A["x"]!="") print}`; `f(A["x"] "")` does not abort.

Fix: every field a record may lack is passed as a value (`X[k] ""`): priority and assignee in `list-render.awk`,
tags in `tags.sh`, tags, related, deps and the title in `context-gather.awk`. Values unchanged.

Guard: the test image has gawk and mawk; `run.sh` runs every suite under the default awk, then under each of
gawk, mawk and busybox awk it finds, skipping one whose version line already ran (in the image gawk becomes the
default `awk`, so busybox is run through its own link). New list-tasks cases (an epic view and sort=priority with
no priorities) were red under gawk only, green after. Container: gawk, mawk, busybox all green; host green.

Not done: the other plugins' awk was not scanned for the same pattern; the trap is written into the repo
CLAUDE.md awk traps for them. In task 1.11.0.
