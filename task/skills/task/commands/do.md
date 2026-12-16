# /task do

Load a task and work on it. This is the main entry point for execution.

## Start

Invoking `/task do` *is* the go-ahead. Do not ask whether to start the task or whether to
set it `in-progress` — just do it. The only questions this section may ask are, with assignees on,
taking over someone else's task in step 3, and the `active_status=conflict` one in step 6.

1. `resolve-task.sh <tasksDir> <prefix> <id>` — id, file, frontmatter, the current workflow
   step and its `step_file=` if one exists. `<id>` may also be an epic-name; an unknown one
   fails with the resolver's error: report it and stop.
2. If the task's status is `rejected` or `completed`, do not start it: drop it from the
   list with `session-active.sh <tasksDir> <prefix> remove <id>` and tell the user. Stop.
3. **Assignees on** (`assignees=` from `resolve-config.sh` is not `off`), before anything is written:
   `assign.sh <projectDir> <id> me --claim`. `claim=claimed` → say "assigned to you". `mine` → say nothing.
   `other` → it is someone else's: ask whether to take it over (`assign.sh <projectDir> <id> me`) or leave
   it. Leave it → stop here: its status and the session's active tasks stay untouched. Exit 3 → ask for the
   user's id (`commands/assign.md`), then retry. An epic is claimed the same way; its sub-tasks are not
   touched here, each is claimed when the Epic flow runs it.
4. `type=epic` → this is the **Epic flow** below, not a plain workflow run.
5. `set-status.sh <tasksDir> <prefix> <id> in-progress` — without asking, and harmless if
   it already is. It writes the status, cascades to the parent epic and updates
   `active-tasks` in one call — report its output as `commands/status.md` describes.
6. If it prints `active_status=conflict`, the session is on an unrelated task. Ask, and do
   exactly what the user picks:
   - **Append** — `session-active.sh <tasksDir> <prefix> add <id> --force`
   - **Switch** — `session-active.sh <tasksDir> <prefix> set <id>`: this becomes the only
     active task. It does **not** change the other tasks' status; if the user wants them
     parked as well, `blocked` is the status for it (`on-hold` is not a valid status).
   - **Cancel** — stop here. Do not work the task; the status change stays, so say so and
     offer to put it back.
   A sub-task whose parent epic is the active task is not a conflict; the script appends it
   silently and says `epic=`.
7. `epic=<name>` → `resolve-epic.sh` and read the epic file. Goal, Scope, Out of Scope and
   Success Criteria constrain every step that follows, architecture most of all.
8. Read the project's CLAUDE.md.
9. Show the summary, then go straight on to **Work the step**:

```
TASK-012: Login / logout endpoints
Epic: TASK-010 — User Authentication System
Status: proposed → in-progress
Type: feature | Priority: high
Current step: 30-assessment
```

## Work the step

Read `step_file=` if there is one; otherwise the one-liner in WORKFLOW.md is the whole
instruction (`references/workflow-system.md`). Then **do the step** — the point is the work,
not a report about it. When it is done, update that row with `set-step.sh <tasksDir> <prefix> <id> <step> <status> [note]`
(never by hand: `references/scripts.md`), add a
section to the task file if the step produced something worth keeping, and ask before moving
to the next step. Ask before skipping a step.

When the current or next step is `implementation` — or `tests`, if substantial code —
enter planning mode (`EnterPlanMode`) first, without asking; present the plan, get approval
via `ExitPlanMode`, then write the code.

**The `context` step starts with the register, before any reading** (PLUG-190). A task built against
something the user said in another task gets reverted, and nobody reads thirty task files to find it:

```
<PLUGIN_ROOT>/scripts/context-gather.sh <tasksDir> <prefix> <id> [--words "w1 w2"] [--docs DIR]
```

It prints, with `file:line`, the user's own words that share the task's words; **the user's words in linked
tasks**, which need no shared word (related, deps, the epic; an epic's sub-tasks, tasks this one names, tasks
mentioning it; then same-epic siblings and hubs, a plan that names many tasks; the newest three each, the link
named on the row); related tasks
(rejected ones flagged: a rejection is a decision); dependencies with their status (another tracker's id is
"state unknown": never guess it); rule lines and the user's words from `docs/` (a marked line, or a row of a
table the user's heading owns); and last, **pointers**: `<file>: lines a, b   (<link>)` for the user's words that
did not fit, from linked tasks and from docs that name this task or its epic, or sit in the epic's folder; a doc's
row lists first the lines that name the task (`these lines name <id>`), then its other quotes. The
task's own file is not quoted: you have it open. Up to 12 KB plus a fifth for the pointers, about 3k tokens a
run (measured: at most 12.9 KB); read it yourself, then open only the lines that matter, **pointed lines
included when the decision rests on them**: a pointer names a line, it does not show it.

**What it cannot see.** Measured on two real registers (PLUG-198), with golden cases chosen by sessions of those
projects, so a small sample: of 15 binding quotes, 10 shown and 3 pointed to; of 50 on another, 8 shown, 22
pointed to, 10 in the task's own file, 10 not reached. Shown is read; pointed counts only if you open the line.
Not reached: a quote in an unlinked task or doc that shares no word with this one (a neighbouring subject, bound
by meaning alone, another language). **When the user writes in another language than the task text, the first
run passes `--words` in both** (`--words "export экспорт nightly ночной"`), not a rerun after a miss. When the
decision is risky, open the linked tasks the extract names. The choices, cheapest first:
- **Cut or noisy** ("… N more", "extract cut"): rerun with the narrower `--words` it suggests, or your own.
- **`common, together one word:`** names words in the titles of most tasks (a plugin or product name). They
  count as one word, so two of them alone do not make a match; if one *is* the topic here, pass `--words`.
- **A free-text topic** instead of an id works the same (`context-gather.sh … "nightly export"`).
- **The project marks the user's words differently** (a quote style, "per <name>:"): pass `--marker` (repeatable).
  Not a quote, whatever the marker: a negated one ("the user, not decided here"), a bold label with nothing said
  after it, and an opening found in three tasks or more ("Closed at the user's review: …") with no marker or
  quoted span after it, which is pointed to instead. A marker as wide as `the user[^.]{0,40}:` still marks a
  line where someone else speaks; keep it narrow.
- **The project is written in another language**: its rule words, user markers and the words naming the user
  in a heading are English by default. Set them once in `.task-config.json`, each an extended regular expression
  matched against the lowercased line and added to the English ones: `"contextRuleWords": "никогда|нельзя|только"`,
  `"contextMarkers": "пользователь (сказал|решил)"`, `"contextUserWords": "пользовател"`. Ask the user before
  writing them; they are the project's.
- **Still too much to read in place**: hand the extract and the lines to open to a subagent (`Explore`) and ask
  for a cited brief. Worth it only then; the hand-off loses detail, and a whole-register read by an agent
  measured ~110k tokens.
Then the step's own definition (docs, code touched) as usual. Record what bears on the task; quote the user verbatim.

**The `reflection` step writes the user's decisions where `context` finds them** (PLUG-203). A decision the user
made in this task that outlives it (a rule, a limit of scope, one option chosen over another) goes into the doc
it governs in the project's docs folder: the final decision and its consequence, with a link to this task for the
reasoning. The task keeps the discussion; no separate decisions log, which would be a second copy. A decision left
only in a task file is reached only through links, and the context step's measured misses were such decisions.
Ask the user only when no doc clearly owns it. A project's own `reflection` step file overrides this.

Use subagents when the work is big enough to pay for them: exploration during assessment or
architecture, parallel research on independent questions, `skilled-developer` for a
well-defined sub-task, `test-architect` for the tests step. Not for a single file read.

## Epic flow

`/task do <epic>` (an epic id, number or epic-name) means "work this epic": its own planning, every open
sub-task, then its own closing steps. A sub-task belongs to the epic through its `epic:` field alone
(`references/epics.md`).

```
<PLUGIN_ROOT>/scripts/epic-dashboard.sh <tasksDir> <prefix> <epic-ref>
```

It returns the epic, every sub-task with its status and priority, a `queue` (the open, unblocked sub-tasks
in work order: in-progress, approved, proposed, then priority, then id), and a `recommend` with a
`recommend_reason`.

1. `set-status.sh <tasksDir> <prefix> <epic-id> in-progress` and read the epic file. Its Goal, Scope, Out
   of Scope and Success Criteria constrain every sub-task.
2. Show the dashboard (below). When resuming after a context reset, run `/task health <epic>` first
   (`commands/health.md`): a stale or already-done sub-task at the queue head is worked twice otherwise.
3. **Planning.** Work the epic's own workflow rows *before* `implementation`, the same way as a task's
   (**Work the step**). Its `subtasks` step is **Kickoff** below when the epic has no sub-tasks yet. Rows
   already `done` are left alone.
4. **Sub-tasks.** Take the head of `queue` and run it as `/task do <that id>`, pausing before each of its
   steps. When it is `completed`, update the epic's "Current State" (which sub-task is done, which one is
   next), re-run the dashboard and go straight on to the next queue head without asking. Blocked sub-tasks
   are never in the queue; name them when the queue runs out.
5. **Closing.** Queue empty → work the epic's remaining rows (tech-debt, reflection). The epic is completed
   only when `recommend_reason=all-done` and the user agrees; with blocked sub-tasks left it stays
   `in-progress`, and say why.

Render the dashboard grouping `in-progress → blocked → approved → proposed`, each task on its own line;
fold `completed` and `rejected` into one line of ids with ✓ / ✗, since the focus is the remaining work.
Omit empty groups.

```
TASK-010: User Authentication System [Epic]
Status: in-progress | Priority: high

Goal: Implement complete auth system (registration, login, sessions, password reset)

Sub-tasks:
  in-progress (1):
    TASK-012  Login / logout endpoints           high

  proposed (2):
    TASK-013  JWT session middleware             high
    TASK-014  Password reset flow                medium

  completed/rejected (1):
    TASK-011 ✓

Next: TASK-012 (in-progress), then TASK-013, TASK-014
```

## Kickoff: an epic with no sub-tasks

Turns an empty epic into a planned set of tasks. It is the epic's `subtasks` step, or the whole of
planning when the epic has no workflow table.

1. Read the epic file; note which of Goal / Why / Scope / Out of Scope / Success Criteria
   are missing or vague.
2. Run the workflow's orientation step for the epic: the step named `context` in the
   project's WORKFLOW.md (some projects name it differently). Its output becomes the epic's
   `## Context`. The step definition owns the procedure; do not improvise one.
3. Ask the user 2–4 targeted questions about the gaps: scope boundaries, priorities,
   constraints, dependencies. Wait for the answers.
4. Write the sharpened sections back to the epic file before going on.
5. Propose the breakdown (title, type, priority and one line each) and get approval:

```
Proposed sub-tasks for TASK-010 (User Authentication System):

1. Registration endpoint            feature  high
   POST /auth/register, email + hashed password
2. Login / logout endpoints          feature  high
   POST /auth/login, DELETE /auth/session

Approve this plan, adjust, or add tasks?
```

   Do not show ids you have not been given — they do not exist until step 6.
6. On approval create each one (`commands/create.md`) with `epic: <epic-name>` set. That field is
   the whole membership: do not list the ids in the epic file.
7. Continue the Epic flow with the sub-tasks.
