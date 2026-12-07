---
name: process
description: Use when a process — any repeatable piece of work, not only software — is to be written down as steps Claude can drive, nested into sub-processes, with each step marked human, AI or script. Write or change a process definition, check it with lint, show its order, run it step by step and resume the run later. Activate on "describe a process", "write down the process", "process definition", "define the steps of the process", "sub-process", "break the process into sub-processes", "lint the process", "check the process definition", "is this process definition valid", "show the process", "in which order do the steps run", "approval coverage", "which steps does a human approve", "automation ladder", "which steps could be a script", "run the process", "start a process run", "next step of the process", "record the step", "resume the process run", "where did the process run stop", "process runs", "child run of the process", "sub-process run", "what waits for me in the processes", "who is the process waiting for", "process waiting for approval", "redo a step of the process", "the input changed, redo the process steps", "stale process steps", "keep the previous answer of the process step", "another round of the process", "the client asked for changes, rework the process", "choose where rework starts", "process input changed, review it", "redo a step inside the sub-process", "which process steps could move up the ladder", "ladder report", "process telemetry", "send the process step to someone", "request text for the process step", "question text for the client in the process", "the answer came by mail", "record who answered the step", "exchange folder for process answers", "how do I reach this person for the process", "process contacts", "process library", "connect a process library", "company processes", "team processes", "full process id", "process-lifecycle", or /process.
---

# Process

A **process** is written down as a definition: a graph of nodes, each saying what it needs, so the
order is derived, never written. A node is a `question`, an `action`, an `approval`, or runs another
process (`call`, `map`). Each `question` and `action` carries its level on the automation ladder,
`L0` human … `L4` script, and every AI node (`L1`–`L3`) is approved by a human somewhere after it.

- **The format and every lint rule:** [`references/format.md`](references/format.md). It is the single
  source. Read it in full before writing or changing a definition, and never restate it.
- **Runs — where they live, events, states, how to drive one:** [`references/run.md`](references/run.md).
  Read it in full before starting, resuming or recording into a run.

`<PLUGIN_ROOT>` below is this plugin's directory. Resolve it relative to this file.

## Commands

| Argument | Does |
|---|---|
| `lint [path]...` | `bash <PLUGIN_ROOT>/scripts/process.sh lint [path]...` — files or directories, default every library; report every finding |
| `show <process> [path]...` | `bash <PLUGIN_ROOT>/scripts/process.sh show <process> [path]...` — the derived order |
| `libraries` | `bash <PLUGIN_ROOT>/scripts/process.sh libraries` — every library and its origin |
| `start <process> [name=value]...` | `bash <PLUGIN_ROOT>/scripts/process.sh start …` — then drive it, below |
| `next`, `record`, `status <run>`; `runs`; `waits [who]`; `request`, `contact`; `redo`, `set`, `reviewed`, `keep`; `ladder` | the same script; [`references/run.md`](references/run.md) |
| _(none)_ | Help the user write or change a definition, below |

Any other argument: say which ones exist, and do nothing else.

## Writing a definition

1. Ask what the process produces, who takes part, and what it starts from (its `inputs`). Propose the
   nodes; the user corrects them. Go down a level only where a node is not yet one executor with a
   checkable result: that node becomes a `call` to a sub-process of its own.
2. For each node, propose its `level`. Be honest: a step that is a judgement is not `L4`.
3. A condition that is a judgement ("if it is worth it") becomes a `question` node; `when` then tests
   its answer.
4. Put an `approval` after the AI nodes — in the same process, or after the `call`/`map` that runs it.
5. Run `lint` on the directory and fix every error before calling the definition done. Show the order
   with `show` so the user sees what they agreed to.

## Running a process

Start it, then repeat: `next`, do or ask what is ready, `record` the result. Stop at `complete`, `failed`
or `escalated`, and tell the user which. To resume a run, run `runs`, then `next` on the run. The run
directory is the memory, so nothing needs to be remembered between sessions.

A step that waits for another person gets its text from `request`; `contact <who>` says how to reach them. Send it through a tool only after the
user approves that sending; otherwise hand the user the text to send (L0). With an exchange folder
configured, `request --exchange` writes it there and `next` picks the answer up. Record any other answer
with `--by` and `--via` ([`references/run.md`](references/run.md), *Other people*).

## Libraries

Processes of a company or a team live in folders of their own, connected to the project as libraries
([`references/run.md`](references/run.md), *Libraries*). To connect one: fetch it into the project (git
clone, a copy from Drive, a hand copy), describe its origin in a `.source.md` (with remote-docs installed,
its procedure; without it, the same keys by hand), and add the folder to `definitions`. Refer to its
processes by full id. **Never change a connected library** unless `libraries` says `writes` other than
`never`: propose the change to its owner, and update the copy when they release a new `version`.

Definitions belong to the project and are committed with it: they are how the project works.
