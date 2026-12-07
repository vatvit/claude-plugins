# process-lifecycle

Write any process down as steps Claude can drive — releasing a plugin, preparing a proposal, onboarding
a client — and keep improving it: see which steps a human does, which AI does with a human approving,
and which are already scripts.

- **A graph, not a list.** Each step says what it needs; the order is derived. Inserting a step never
  renumbers anything, and steps with nothing between them can run in any order.
- **Questions are steps.** "Which version jump?" or "Is this worth a README line?" is a `question` node
  with options and a default. A condition then tests its answer, so a judgement is never hidden inside
  a condition.
- **Sub-processes.** A step can run another process (`call`), or one per item of a list (`map`).
- **The automation ladder.** Every question and action is marked `L0` human … `L4` script. The goal is to
  move steps up it as they prove themselves.
- **A human approves AI work.** Every AI step needs an approval after it, in its process or above it.
  `lint` refuses a definition where one is missing, and warns when one approval covers so much that it
  turns into a rubber stamp.
- **Pure bash + awk.** No runtime, no API, no HOME needed.

## Use

```
/process-lifecycle:process                              # write or change a definition with Claude
/process-lifecycle:process lint processes/              # check every definition under a directory
/process-lifecycle:process show plugin-release processes/   # the derived order
/process-lifecycle:process start plugin-release change=abc  # run it: Claude asks, does, records
```

- **Runs that resume.** A run copies the definitions it uses and logs every answer, approval and result in
  one markdown file in the project. A `call` or `map` step starts child runs, pinned to the same
  versions, and the approval above them shows a digest of what they did. A step can wait for a person, a
  date or a check; `waits` lists what waits for whom across every run.
- **Stale steps.** `redo` a step, `set` a new input, or edit a file an input names: only the steps
  built on it are worked again. A redo inside a sub-process resumes it and reaches the steps after it
  in the caller.
- **Iterations.** Where the area of change is a judgement, the process can leave it to you: an approval
  outcome such as `changes` (`rework:`), or a change to a reviewed input (`review:`), waits until you
  choose the earliest step to redo, or say it needs none. A stale question whose answer still holds is kept in one
  call (`keep`), not asked again.
- **Other people.** `request` prints a self-contained text for a step that waits for someone, to send any
  way, with an `ask:` line in the respondent's own terms for someone outside the team; their answer is recorded with who gave it and where it came from (`--by anna --via mail`). With an
  exchange folder (synced by Drive, git, anything), requests and answers travel as files, one author each.
  How to reach each person is your own file by default; a team's or company's may add to it, and yours wins.
- **Libraries.** Processes may come from several folders: the project's own, and the company's or a team's,
  fetched by git or copied. Each is named, its processes are `<library>/<process>`, and `libraries` shows
  where each came from (its `.source.md`).
- **Ladder report.** `ladder` reads every run and names steps to move up the ladder (clean N runs in a
  row), down (often reworked), or questions always answered alike, with the evidence. A later session picks it up where it stopped, and a later edit of the
  definition never changes a run that has already started. Steps whose `when` is false are skipped and logged.

`show` prints one numbered line per layer of the order, with call/map children expanded below their step:

```
plugin-release 0.1
   1. plugins          question L2
   2. each             map          -> plugin-release-one, per item
      plugin-release-one 0.1
         1. bump             question L2
            tests            action   L4
            ...
   3. approve          approval L0  by user
   4. commit           action   L2  when approve = accepted
```

The format is in [`skills/process/references/format.md`](skills/process/references/format.md); runs in
[`skills/process/references/run.md`](skills/process/references/run.md).

## Status

0.14: definitions are written, checked and run, with sub-processes, waits, stale steps and iterations; a ladder report
shows which steps could move up, down, or become scripts; processes may come from several libraries; and
a step can be sent to another person as a request, by hand, a tool, or an exchange folder.

## Upgrading

What a project needs after you update to a release. A release not listed here needs nothing beyond
updating and running `/reload-plugins` in every open session.
