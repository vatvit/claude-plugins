---
title: "process-lifecycle: libraries — several definition folders, origin from .source.md, full ids <library>/<process>"
status: completed
priority: medium
tags: ["process-lifecycle-plugin"]
created: 2026-12-06 19:00
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | lib.sh pl_collect/pl_defs_dir, graph.awk pk/runs, run.awk start/reach, process.sh load/start/newchild |
| 2 | requirements | done | Acceptance criteria + Decisions section (bare id = own library, no search order) |
| 3 | assessment | done | backward compatible: one folder keeps bare ids, lint/show with paths unchanged |
| 4 | poc | skipped | — |
| 5 | domain-lens | skipped | — |
| 6 | architecture | done | pl_libraries → file<TAB>library map (LIBS) → graph.awk pid = <library>/<id>, resolve(); snapshot defs/<library>/, pl_snapmap |
| 7 | tests | done | library.test.sh B1–B11 (8 red first); 8 mutations in mutate.sh |
| 8 | subtasks | skipped | — |
| 9 | implementation | done | process-lifecycle 0.8.0 |
| 10 | tech-debt | done | none taken |
| 11 | reflection | done | run.md Libraries; format.md run; SKILL Libraries + triggers; README; plugin CLAUDE.md invariant; root vocabulary |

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

## Decisions

Decided here (autonomous run; the user may revisit).
- **`definitions` takes a list** (a JSON array, or a comma-separated string). The **first folder is the
  project's own library**: its name is empty, so its processes keep bare ids and every project with one
  folder works exactly as before.
- **A connected library's name** is `name:` in its folder's own `.source.md`, else the folder's basename.
  It may contain `/`. Two libraries with one name are refused.
- **A bare id means "in my own library"**: in a definition, the library the file is in; in `start` and
  `show`, the project's own. Another library is always named in full (`company/release`). A bare id found
  only elsewhere gets a hint with the full ids. No search order, so nothing is ever silently shadowed.
- **The snapshot keeps the layout** (`defs/<library>/<process>.md`), so a run resolves names exactly as at
  start. A run id is the full id with `/` as `-`, then the time.
- **`libraries`** lists every library: name, folder, process count, and from `.source.md` `provider`,
  `remote-url`, `writes` (default `never` for a connected one), `scope`. `lint` and `show` without paths
  read every library together.

## Depends on

PLUG-167 (remote-docs: `provider: git | copy`) for libraries fetched by git or by hand; the rest does not wait for it.

## Result

process-lifecycle 0.8.0. `definitions` takes a list; the first folder is the project's own (bare ids), every
other is a library named by its `.source.md` `name:` or its folder, `/` allowed. Full ids
`<library>/<process>`; a bare `run:` resolves in its own library only, with a hint naming the full ids it
may mean (`lint`, `show`, `start`). The snapshot keeps the layout (`defs/<library>/`), run ids carry the
full id with `/` as `-`. New command `libraries`: name, folder, process count, and `provider`, `remote-url`,
`writes` (default `never` for a connected library), `scope` from `.source.md`. `lint` / `show` with no path
read every library.

Deviation from the criteria: the origin (`provider` / `remote-url` / `writes` / `scope`) is shown once, by
`libraries`, not repeated in `show`, `runs` and `next`; those show the full id, which names the library.
The run snapshot holds no `.source.md`, so a run could only show the origin as of now, not as of start.

## Current State

Done 2026-12-06: suites green on the host, bash:5 and without HOME; mutations all killed. Next: PLUG-169.
