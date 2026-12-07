# Running a process

A **run** is one pass through a process. It remembers where it stopped, so it can be resumed in any later
session. The definition format is in [`format.md`](format.md).

## Where things live

| What | Default | Key in `.process-lifecycle.json` |
|---|---|---|
| Definitions | `<project>/processes/` | `definitions` (one folder, or a list: *Libraries* below) |
| Runs | `<project>/.process-lifecycle/runs/` | `runs` |
| Exchange folder | none | `exchange` (*Other people* below) |
| Contacts | your own file only | `contacts` (*Other people* below) |

The project is `$CLAUDE_PROJECT_DIR`, else the git top level, else the current directory. Both keys are
optional; a relative path is relative to the project. Nothing is written outside the project, and HOME is
never needed. Committing runs is the project's choice.

## Libraries

Definitions may come from several folders, each a **library** with one origin and one owner: the
project's own, and others connected to it (the company's, a team's), fetched by git, from Drive or copied
by hand. Fetching is Claude's or the user's job; the plugin only reads local `.md` files.

```json
{ "definitions": ["processes", "lib/company", "lib/team"] }
```

- **The first folder is the project's own.** Its processes keep bare ids (`release`), so a project with one
  folder works as before.
- **Every other folder is named** by `name:` in its `.source.md`, else by its folder name. A name may
  contain `/` (`acme/team-a`); its levels mean nothing to the plugin. Two libraries with one name are refused.
- **A full id is `<library>/<process>`**: `company/release`, `acme/team-a/release`. One process id in two
  libraries is no clash.
- **A bare id means "in my own library"**: in a definition, the library its file is in; in `start` and `show`,
  the project's own. Another library is always named in full. A bare id found only elsewhere gets a hint
  with the full ids; nothing is searched, so nothing is silently shadowed.
- **`.source.md` is read as data**, the same card remote-docs writes (`provider`, `remote-url`, `writes`,
  `scope`); no plugin is needed for it. `libraries` lists every library with its origin. A connected library
  is read-only (`writes: never`) unless its card says otherwise: change a process at its source and release
  a new `version`, never in the copy.
- `lint` and `show` with no path read every library together.

## A run is a directory

```
<runs>/<full id, / as ->-<YYYYMMDD-HHMMSS>/
├── run.md     frontmatter (run, process, version, started) and the log
└── defs/      a copy of every definition the run can reach, taken at start: the project's own at the
               top, another library's under defs/<library>/
```

- **Pinned.** The run reads only its `defs/`. Editing a definition later never changes a run that has
  already started.
- **The log is the state.** `run.md` has an append-only table: `| time | node | event | value | by |`.
  Every view is derived from it, so the directory alone is enough to resume. Never edit a row; record a
  new one.

## Commands

```
process.sh libraries                            every library: name, folder, processes, origin
process.sh start <process> [name=value]...      lint the reachable definitions, copy them, log the inputs
process.sh next <run>                           what to do now
process.sh record <run> <id> <event> [value] [--by who] [--via source]
process.sh request <run> <id> [--exchange]      the text to send to whoever a ready question or approval waits for
process.sh contact [who]                        how to reach a person, from the contact layers
process.sh status <run>                         every step with its state
process.sh runs                                 every run with its state
process.sh waits [who]                          every ready step that waits for someone or something
process.sh keep <run> <id>...                   a stale question's previous answer, recorded again
process.sh redo <run> <id> [reason]             the step and everything below it are worked again
process.sh set <run> name=value                 change an input; the steps that read it are worked again
process.sh reviewed <run> <input> [reason]      a reviewed input's change needs no rework
process.sh ladder [process]                     steps to move up or down the automation ladder, with evidence
```

`start` refuses a process that does not pass `lint`, an unknown input, and a missing one. A sub-process
whose AI steps are approved only by its caller cannot be started on its own. Start the caller, or give the
sub-process an approval of its own.

## Events

| Step kind | Event | Value |
|---|---|---|
| `question` | `answer` | required; one of `options` when it has them |
| `approval` | `approve` | the outcome: one of `options`, or `accepted` when it has none |
| `action`, `call`, `map`, `wait` | `done` or `fail` | optional note; for `fail`, the reason |

A step is recorded once, and only when every step it `needs` is finished. The scripts log a few rows of their own:
`skip` (a false `when`), `spawn` (a child run), `reset` (`redo`), `version` (a file input's checksum), `reopen` (a
finished call/map whose child run is worked again), `reviewed` (`reviewed`). A value is one line, with no `|`.
`--by` says who decided: `user` for the user, a person's name, or nothing for the session itself.

## States

A step is `open` (waiting for what it needs), `ready`, then one of the following. `status` shows the state in
a 16-letter column and cuts a longer one with `...`; the full value is in the log and in `next`.
- `done`
- `answer:<value>`
- `approve:<value>`
- `rework:<value>` (an approval outcome named in `rework:`; not finished, see *Stale steps*)
- `skipped`
- `failed`
- `escalated`

- **`when`.** It is evaluated once every step the node needs is finished. A false one logs `skip` with
  the condition, and the step counts as finished. `and` binds tighter than `or`. A ref to a skipped
  question has no answer, so `=` is false and `!=` is true.
- **`on-fail`.**
  - `fail` (the default) ends the run as `failed`.
  - `retry N` leaves the step ready until it has failed N+1 times.
  - `escalate` parks it as `escalated` until a human records `done` (go on) or `fail` (the run fails).
- **The run** is one of the following:
  - `failed` if any step failed;
  - `complete` when every step is finished;
  - `rework` while a rework outcome or a reviewed input's change waits for the user to choose where
    rework starts;
  - `escalated` while a step waits for a human;
  - otherwise `running`.

## Child runs

When a `call` or `map` step is ready, it starts its child runs: one for a call, one per item for a map.
- **Id.** A child run is an ordinary run with the id `<run>.<step>` (call) or `<run>.<step>-<n>` (map).
- **Snapshot.** It gets a copy of the parent's `defs/`, so it is pinned to the version the parent started with.
- **Frontmatter.** It names its `parent` and the step that started it.
- **Parent log.** The parent logs a `spawn` row for it.

The step shows as `running` until every child is `complete`; then it is logged `done`. When a child
fails, the step is logged `fail` and its `on-fail` applies. A call/map step is never recorded by hand,
except to resolve an `escalate`.

**A redo inside a child run reaches its parents.** When a finished child run is worked again (`redo` or
`set` in it), the parent logs `reopen` for the step that ran it: the step is running again with the same
child runs, and everything built on it in the parent goes stale. `redo` and `set` settle every parent up
the chain at once. To rework from a step inside a call, redo that step in the child run; `redo` of the
call step itself starts the child over as a new generation.

**A child run checks no file inputs.** Its inputs come from its parent, which checks the files: a change
there makes the call stale (a new generation) or waits for review.

An approval's `next` shows what it covers:
- `covers:` lists the AI steps above it in this run, with their results;
- one `child` line per covered child run gives that run's state and its AI results.

That is what the human approves.

## Waits

Nothing runs in the background. A wait is checked when someone looks: `next`, `status` or `waits`.

- **A person.** An approval `by` someone other than `user`, or a question `from` someone, is ready
  but `next` says `waits for <who>`. Whoever has the run records the answer when it arrives, with
  `--by <who>`. Passing it on (a message, a shared document) is people's work. Claude may draft it.
- **A time.** A `wait` with `until` shows as `waiting` until the UTC time has passed, then it is logged
  `done` by itself. Recording `done` earlier overrides it.
- **A check.** A `wait` with `check` shows as `check`. Claude runs the script as written, with its
  arguments passed as plain values and never through `eval` or `sh -c`. When it passes, Claude records
  `done`. When it does not pass yet, nothing is recorded.

`waits` lists every ready step across the project's runs that waits for someone or something, grouped by
who: a person's name, `user` (L0 questions and approvals by the user, and a run in `rework`), `time` or `check`. `waits user` is
"what waits for me".

## Stale steps

New information reworks only what it touches: the earliest affected step and everything built on it.
- **`redo <run> <step> [reason]`** logs a `reset` row. The step and every step that needs it, directly or
  through others, go stale. A step with no result yet has nothing to redo.
- **`set <run> name=value`** logs the new input. Every step that reads it goes stale, with everything
  below: a step that needs it, tests it in `when` or a `default`, or hands it to a child run. The same
  value changes nothing.
- **A file input.** When an input's value is a relative path to a file in the project, the run logs its
  checksum as a `version` row. Whenever the run is looked at, a changed checksum logs a new `version`
  row, and the steps reading that input go stale with the reason `<path> changed`. The file is only
  checksummed, never run.

A stale step keeps its old rows as history; they stop counting. It shows as `ready, stale` or
`open, stale` in `status`, and `next` gives the reason. A stale call/map starts new child runs, with a
generation in the id (`<run>.<step>.g2`, `<run>.<step>.g2-1`); the old ones stay. A run that was
`complete` or `failed` is `running` again.

A stale question that had an answer shows it in `next` (`previous answer: m`). When it still holds,
`keep <run> <id>...` records it again, several steps in one call, in the order given (a later one may
need an earlier one), each checked as `record` checks an answer; the log row is an `answer` by `kept`.
The same answer again, kept or typed, is not a rework in the ladder report.

An approval outcome such as `changes` resets nothing by itself. Ask the human which step to redo, then
run `redo`.

**Choosing where rework starts.** The area of change is a judgement, so a process can leave it to the user:
- **An outcome that means another round.** An approval with `rework: changes` recorded `changes` is
  `rework:changes`, not finished: what needs it waits, the run is `rework`, and `next` and `waits user` say
  so with what the approval covers. A `redo` of a step above it (here or in a child run) resets it with
  the rest. Recording another outcome instead (`declined`) ends the round.
- **An input that is reviewed, not read.** For an input in the frontmatter's `review:`, a new value or a
  changed file makes nothing stale. The run is `rework` until the user either runs `redo` on the earliest
  step the change affects (here or in a child run), or runs `reviewed <run> <input> [reason]` when it
  needs no rework. A `redo` or `set` in a child run logs the parents' waiting changes `reviewed`, with
  where the rework started.

## The ladder report

A step moves up or down the ladder on run data, not opinion. The log already holds the evidence: when
each step became ready and got its result, its failures, its redos, and the outcome of the approval above
it. `ladder` reads every run of the project (child runs included) and names the candidates:

- **`up`.** An L1–L3 question or action that was clean in the last `ladderUp` runs, with the average
  minutes it took. Clean means no fail, no redo, and every approval above it accepted. An approval
  accepts when its outcome is `accepted` or the first of its `options`. From L3, the next step up is a script.
- **`down`.** An L1–L4 step reworked in at least `ladderDown` percent of its runs, once it has
  `ladderMin` runs. Reworked means failed (even if a retry then passed), redone (a question answered the same
  again is not), or an approval above it asked for changes.
- **`same`.** An L0–L2 question answered the same in the last `ladderUp` runs: make the answer its
  default, or a rule.

Evidence counts only the runs at the step's current level, so a step that was just moved starts afresh.
The report proposes; a human changes `level` in the definition and releases a new version.

| Threshold | Default | Key in `.process-lifecycle.json` |
|---|---|---|
| clean runs in a row to move up | 5 | `ladderUp` |
| rework percent to move down | 30 | `ladderDown` |
| runs before a step can move down | 3 | `ladderMin` |

## Other people

A step `from:` or `by:` someone other than the user waits for them. The run's log has **one writer**, its
owner: their answer reaches it as a `record` with `--by <who>` and `--via <where it came from>`, logged in
the `by` column as `anna via mail 2026-12-06`.

Delivery climbs a ladder, like a step does; take the lowest rung that works for that person:
- **L0, always.** `request <run> <step>` prints a self-contained text: the step, who it is for, the run's
  inputs, the step's own text, the options and default, and for an approval what it covers. The user sends
  it any way they like and passes the answer back; record it with `--via` naming the channel. For someone
  outside the team give the step an `ask:` line: the request then carries that question in place of the
  step's text, and neither the run's inputs nor the approval's digest, which are the team's.
- **A tool the session has** (mail, chat): Claude sends the same text and reads the reply, **each sending
  approved by the user**. The scripts never touch the network.
- **An exchange folder**, for people who answer often: a local folder (`exchange` in
  `.process-lifecycle.json`) synced by anything both sides have (Drive, git, a file share). Each file has
  one author:
  - `request <run> <step> --exchange` writes the owner's `<exchange>/<run>/<step>.request.md`;
  - the respondent writes `<exchange>/<run>/<step>.<who>.answer.md`, with `value: <answer>` in its
    frontmatter (anything below it is a note for people).

  `next`, `request` and `waits` read the answer files, validate each as `record` does, and log it as
  `<who> via exchange <run>/<file>`. A file that does not validate is reported and left for its author to
  fix. A file already in the log is never read again, so a `redo` does not bring an old answer back;
  nothing in the folder is ever deleted.

**How to reach a person is local by default**, never written in a definition. `contact <who>` merges
markdown files, one `### <who>` section of `key: value` lines per person (`mail:`, `chat:`, `phone:`, any
key), narrowest layer first:
1. your own, per account: `${CLAUDE_CONFIG_DIR:-~/.claude}/process-lifecycle/contacts.md`;
2. the files listed in `contacts` in `.process-lifecycle.json`, in order: the project's, a team's, the
   company's (a team or company file usually sits in a shared folder or a library).

Key by key, the first layer that sets it wins, and `contact` says which layer each key came from. Nobody
recorded means L0: the user passes the request on. The plugin never writes a contacts file; a missing
one is noted and skipped.

Without git or signatures, `--by` and an answer file's `<who>` are claims: they say who answered, they do
not prove it. In an exchange folder, the folder's permissions are what back them.

## Driving a run (for Claude)

1. `next` → for a `running` call/map, drive each child run it lists the same way (`next <child id>`); for
   each ready step:
   - **L4:** run its `run:` script.
   - **L1–L3:** do the work, as the instruction says.
   - **L0 and approvals:** ask the human. With `options`, use your question tool: the options are the
     choices, and the `default` that `next` printed comes first, marked recommended. Without options,
     ask in text and offer the default. An L2 question is the same, but you propose the answer.
   - **Waits:** run a `check`. A `waiting` time is left as it is. A step that `waits for` a person: offer to
     send its `request` (*Other people* above), then leave it.
2. `record` the result. Use `--by user` when the user decided.
3. Repeat until `next` says `complete`, `failed` or `escalated`, or only waits are left. Then tell the
   user who or what the run waits for.
4. **`rework`:** show the user what changed (the outcome, or the input and its file) and the steps it may
   affect; ask which is the earliest. Then `redo` it, in the child run that holds it, or record `reviewed`.

The scripts never execute a step's `run:` themselves. They only read the run and append to it.
