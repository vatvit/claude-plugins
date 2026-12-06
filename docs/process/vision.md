---
title: Process plugin — vision
description: Draft vision of a future `process` plugin: any process described as steps that Claude drives, with nesting and a ladder from human to script. Agreed points and open questions.
---

# Process plugin — vision

Plugin name: **`process-lifecycle`** — it covers the lifecycle of a process, not only its execution:
describe → run → measure → move steps up the ladder to scripts → release a new version.

Status: **in progress.** What is listed under *Agreed* is decided; the rest is open. The plugin is
built in slices (epic PLUG-159); what it does today is in its README — [`process-lifecycle/`](../../process-lifecycle/README.md).

## Idea

Any process — not only software development — can be written down as steps, order and instructions.
Then Claude can drive it: remind, prepare, do parts of it, and wait for people. Processes consist of
sub-processes, so the description is recursive.

Goals: make a process and its sub-processes as predictable as possible, use AI wherever it helps, find
the algorithmic parts and turn them into scripts, and so make the process faster.

Related method: AWS AI-DLC (AI-Driven Development Lifecycle) — AI plans and asks, a human validates, then
AI executes; repeated for every activity. AI-DLC is one process; this plugin is a language in which such
processes are written.

## Model

- **Definition vs run.** A definition is the versioned template; a run is one execution of it, pinned to
  the definition's version.
- **Step**: inputs and outputs (contract), a checkable done-criterion, an executor level, an approval,
  an instruction, telemetry.
- **Automation ladder** of a step: L0 human · L1 AI assists · L2 AI does, human approves · L3 AI does,
  human samples · L4 script. A step moves up (or down) on run data, not opinion.
- **Nesting**: a step may be another process — `inline`, `call` (child run, parent waits), `spawn`
  (parallel), `map` (per item of a list). A child run gets only its own inputs, never the parent's history.

## Agreed

1. **Three layers of context.**
   - Knowledge (what is true and why) — docs-manager, remote-docs for external material.
   - Prescription (how we do it) — the process definition, in a format the `process` plugin owns; the
     *why* of a process lives in `docs/` and the definition links to it.
   - History (what happened in one run) — the run; `task` for units of work.
   A run reads the docs its steps declare; what a run learns goes to `docs/` through a reflection step.
2. **No API — subscription and sessions only.** A `call` runs in the same session, optionally as a
   subagent (part of the session, not the API). Parallel work on one machine and tree uses crew.
   **Git may be absent.** Communication between people stays with the people; Claude helps keep the
   shared artifacts they use for it. A shared questions log is one known example of such an artifact;
   the tool and implementation for the plugin are not decided.
3. **A run can wait for things outside the user and Claude.** Wait kinds: `approval(by)`,
   `input(from)`, `until(date)`, `check(script)`. There is no daemon: a wait is checked when someone
   looks (session start, status, inbox); `delay` may check it at night as an option.
   `/process inbox` shows what waits for *me* — approvals, inputs, and questions from other people.
4. **Every AI step is approved by a human** — on itself, later in the process, or higher in the
   hierarchy. The linter checks this coverage. An approval shows a digest of what it covers. Risk
   accepted that a high-level approval becomes a rubber stamp; the linter warns past a recommended
   threshold of nesting depth, complexity or volume under one approval.
   An L4 script is approved once per version (as in `delay`), not on every run.
5. **`process` is a separate plugin.** It borrows *decisions* from `task` (parallel-safe ids, a fixed
   status set, a step table in the file, a Current State section, editable before execution and
   append-only after) and implements them itself. `task` is optional inside a process.

## Plugin dependencies

A plugin may **optionally** use another: with it, it does more; without it, it still works. No strict
dependencies. And **no two plugins do the same thing, partly or fully** — logic that happens to look
alike is acceptable, two plugins owning one responsibility is not.

6. **Libraries and versions.** Definitions are plain `.md` files on the local machine, whatever brought
   them there: git, Google Drive, a copy by hand. The format never depends on the storage, and the plugin
   reads local folders only; fetching and refreshing them is Claude's work, with whatever tools the
   session has (git, remote-docs, the user).
   - **A library** is a folder of definitions with one origin and one owner, fetched as a unit: a
     company's repository, a team's Drive folder, a copy from a colleague. The project's own
     `processes/` is a library too. A project may use several (company, teams, its own).
   - **Its origin card is remote-docs' `.source.md`**, read as data (`provider`, `remote-url`, `purpose`,
     `writes`, `scope`), so remote-docs, docs-manager and this plugin share one card format and no code.
     Folders of plain files fetched by git or by hand need `provider: git | copy` there (PLUG-167).
   - **A library is read-only by default** (`writes: never`): Claude does not change definitions in
     normal work. A change is made at the source and released as a new `version`.
   - **Names.** A library has a stable name, which may contain `/` (`company-a`, `company-a/team-a`). It
     names where definitions come from, not the org chart, and the plugin gives its levels no meaning.
     A process's full id is `<library>/<process>`. Inside its own library, a bare id is enough, and other
     libraries are referred to by full id. Two libraries can never collide, and a duplicate inside one
     library is `lint`'s `dup-process`. Whose it is (`scope`) stays in `.source.md`, out of the name.
   - **Versions.** A new run takes the current version; a started run finishes on its own, because it keeps a
     **snapshot** of the whole reachable tree, sub-processes included (`defs/` in the run).
7. **Kinds of processes are not hard-coded.** Once per subject or many times, re-run on changed inputs
   or as alternatives — these are examples; a kind is a combination of properties (subject, how many
   runs per subject, what triggers a re-run, how a re-run relates to earlier ones).
8. **One session — one context.** Several sessions may run in parallel in different projects. A
   project's context never goes into the company's context. Proposed: every step output declares its
   destination (company / project / personal) and a write to the company is explicit; a run's state
   lives in its subject's context, and a process whose subject does not exist yet starts with the step
   that creates it.

9. **The primitive of a definition is a dependency, not an order.** A definition is a graph of nodes;
   a node is a step that produces zero or more artifacts and declares what it needs. Order is derived;
   no numbers. A re-run marks stale the nodes below a changed input and redoes only them. A linear list
   of steps is the special case where each step needs the previous one. Approvals and waits are nodes
   without artifacts. The plugin shows the graph as a list or tree; docs-manager may draw it, optionally.
10. **A question is a kind of step; a questionnaire is a process made of such steps.** There is no
    separate questionnaire mechanism: `needs`, a `when` condition, a default (which may depend on earlier
    answers) and where the result is written are the same for every step. Claude asks a question with its
    own question tool; the answer is recorded in the run. The condition syntax may borrow from XLSForm
    (`relevant`, `default`) rather than invent one. `kickoff`'s questionnaire becomes a process
    definition. Accepted as an experiment: if it hits limits, it is reworked.

11. **`kickoff` is not split and keeps its own questionnaire engine for now.** When `process-lifecycle`
    can ask questions, the two engines duplicate each other; that duplication must then be tracked as
    a task. When or whether `kickoff` moves onto `process-lifecycle` is not decided.

12. **Working with other people is separate from where definitions live**, and the transport differs per
    person, because people may be outside the team or the company and use any tools.
    - **The run's log has one writer**, its owner. Another person's answer or approval reaches it as a
      record with `--by <who>` and where it came from.
    - **Delivery climbs a ladder like a step does.** L0 always works: Claude drafts a self-contained
      request, the user sends it any way and passes the answer back. Next, Claude sends and reads it
      through a tool the session has (mail, chat), each sending approved by the user. At the top, an
      exchange folder holds request and answer files, each file written by one person, synced by Drive or git.
    - **The plugin's part** is the request text, the answer with its source, and reading an exchange folder.
      Scripts never touch the network; Claude does the sending.
    - **How to reach a person is local by default**, never in a shared definition. A team's or a
      company's layer may be shared, and the narrower layer wins key by key (`user > project > team > company`).
    - Without git or signatures, `by:` is a claim: the folder's permissions are what back it.

## Lessons from an earlier attempt

An earlier attempt described one large business process as documents for people and Claude (a catalogue
of artifacts, an instruction + template pair per artifact, shared questions logs, an iteration cycle).
What carries over to a generic plugin:

- **Re-work is driven by new information**, not by a schedule: find the area of change, redo the
  earliest affected artifact and review everything built on it. That is staleness propagation over an
  artifact graph.
- **Dependencies are written in one place** ("builds on"); a second copy of the order drifted and was removed.
- **Address by id, never by number in a name** — inserting a step renamed dozens of files.
- **Pin the definition** — the definition changed under live work, including a renumbering by a
  parallel person mid-run.
- **Write each step's result down at once** — decisions were lost to context compaction.
- **Keep connector limits out of the process** — a rule tied to what a connector could write changed
  four times in two days.
- **Derived indexes go stale silently** unless something checks them.
- **Storage where "absent" and "not visible to me" look alike** causes duplicates.
- **A template copied into a run drags its instruction along** and goes stale.
- **An approval delegated to a "draft vs recorded decisions" check** works only if the decisions were
  recorded before the draft — a check for the linter.
- A living document plus releases on explicit request; a drift check before anything is shown outside.

## Open questions

- Pilot: plugin release, as a [paper prototype](prototype-plugin-release.md).
