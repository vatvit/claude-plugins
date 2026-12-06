---
title: "process-lifecycle: libraries — several definition folders, origin from .source.md, full ids <library>/<process>"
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

Agreed in [vision](../docs/process/vision.md), point 6. Today `definitions` is one folder and a process id is
global. A project may use several libraries (company, teams, its own), each a folder of plain `.md`
definitions with one origin and one owner, fetched by Claude with whatever tools the session has.

## Acceptance criteria

- `definitions` in `.process-lifecycle.json` takes a list of folders; the default stays `processes`.
- A library's name comes from its folder (its `.source.md`, read as data, may name it); it may contain
  `/` and its levels carry no meaning. The project's own folder is a library too.
- A process's full id is `<library>/<process>`. A bare id in `run:` resolves inside its own library first;
  another library is referred to by full id. `start`, run ids, the run snapshot (`defs/`) and `ladder`
  work with full ids, and two libraries with the same process id never collide.
- `lint` checks references across libraries (`run` names an unknown full id); `dup-process` stays per library.
- `show`, `runs` and `next` say which library a process comes from; with `.source.md` present, its
  `provider` / `remote-url` / `writes` / `scope`.
- A library with `writes: never` (the default for a connected one) is never changed by the plugin; the
  skill says to change the source and release a new `version`.
- Works with no `.source.md` at all and with no git (plugin independence; remote-docs not required).

## Depends on

PLUG-167 (remote-docs: `provider: git | copy`) for libraries fetched by git or by hand; the rest does not wait for it.

## Current State

Filed 2026-12-06. Not started.
