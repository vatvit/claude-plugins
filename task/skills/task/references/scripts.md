# Scripts

All at `<PLUGIN_ROOT>/scripts/`, resolved relative to this plugin — never from a pasted
absolute path, and in a hook via `${CLAUDE_PLUGIN_ROOT}`. Pure bash + awk, no dependencies.

Every script takes `--help`, and that text is the authority on its arguments. What follows
is what each is *for*, and the guarantees that are not obvious from the usage line.

| Script | For |
|--------|-----|
| `resolve-config.sh <project-dir>` | project → `tasksDir`, `prefix`, `nextId`, `configFile`, `configScope`, `projectDir`. A linked git worktree resolves to the main tree. Run before anything else. Exit 1 = unconfigured project. |
| `allocate-id.sh <project-dir> [--count N \| --stdin]` | the only sanctioned way to get an id. Prints `TASK-205=/abs/path`. |
| `resolve-task.sh <tasksDir> <prefix> <id>` | one id, or an epic-name (via `resolve-epic.sh`) → `id=`, `file=`, every frontmatter field, the current workflow step and its `step_file=`. Exit 1 = no such task or epic. |
| `read-tasks.sh <tasksDir> <prefix> [flags]` | every task's frontmatter, as JSON or as TSV records, plus with `--excerpt=N` the start of its summary. The plugin's only bulk reader. |
| `list-tasks.sh <tasksDir> <prefix> [args]` | the finished `/task list` output — filters, grouping, sorting, collapsing, epic views; `digest` for one block per task with its excerpt. |
| `set-status.sh <tasksDir> <prefix> <id> <status>` | status write + parent-epic cascade + `active-tasks` update, in one call. Refuses a status outside the six; `/task list` reports a file that has one (`! <id>: invalid status`). |
| `set-step.sh <tasksDir> <prefix> <id> <step> <status> [note]` | the one writer of the workflow table. `step` is the row's number or name (any case; spaces and hyphens ignored); `status` is `done`, `skipped`, `in-progress` or `-` (`—`); a note left out keeps the cell. `--stdin` takes several rows, `step<TAB>status[<TAB>note]`, so closing a task is one call. All rows or none: an unknown or ambiguous step exits 2 and writes nothing. Prints each change and the new `current_step=`. Never touches the task's `status:`. |
| `tags.sh <tasksDir> <prefix> list \| add <id> [--new] <tag>... \| remove <id> <tag>...` | the tags in use with counts; adding or removing a task's tags. `add` refuses a tag not yet in use without `--new` (`tags.md`). `candidates <tag> [--match kw,...] [--all]` is a backlog review's shortlist; writes nothing. |
| `session-active.sh <tasksDir> <prefix> <action> [id]` | the session's `active-tasks` list. The id may be a number, a full id or an epic-name; the list stores full ids only, and an entry that is not one is dropped alone on read, never the whole list. No storage helper configured → `status=unavailable`, exit 0. |
| `resolve-epic.sh <tasksDir> <prefix> <epic-ref>` | epic-name **or** id → epic metadata, same format as `resolve-task.sh`. Exit 1 = not found or not an epic. |
| `update-epic-index.sh <tasksDir> <prefix>` | rebuilds `_epic-index.json`. Idempotent, diff-guarded. |
| `epic-dashboard.sh <tasksDir> <prefix> <epic-ref> [--mode status\|health]` | epic + every sub-task (by `epic:` field) in work order + the `queue` still to work + a recommendation, as JSON. `--mode health` adds the `health` leads (`stale`, `waits_user`, `waits_external`, `maybe_done`, `maybe_duplicate`) for `/task health` (`commands/health.md`); `--backlog [--tag T]` instead of an epic gives the same leads for every open task; options in the script header. |
| `context-gather.sh <tasksDir> <prefix> <id\|topic> [--words "…"] [--docs DIR]… [--marker ERE]… [--max N] [--budget BYTES] [--common PCT]` | read-only extract for the `context` step: the user's quoted words, the user's words in linked tasks (no shared word needed), related and rejected tasks, docs rules and the user's words in docs, pointers to the words that did not fit, dependencies with status, rule lines in the docs, each with `file:line`; keeps its own byte budget and says when it cut; the task config's `contextRuleWords`, `contextMarkers`, `contextUserWords` add the project's own words (another language) to the English ones (`commands/do.md`, *Work the step*). |
| `context-eval.sh <tasksDir> <prefix> <cases-file> [--baseline FILE] [context-gather options]` | read-only: how many of a project's binding quotes the extract shows. A case is `<id>TAB<phrase>[TAB note[TAB words]]`; prints per case found/pointed/own/missed (pointed: a line named in the extract, not shown, so it counts only if the reader opens it) (own: only in the task's own file, which the extract leaves out), section, the `file:line` that held the phrase (a copy or the original), bytes, then `found N of M; pointed P; own O`; `--baseline` names cases lost and gained, ranking found over pointed over missed. For measuring a change to `context-gather.sh`, not for the `context` step. |
| `id-source.sh <project-dir> git\|local\|sync\|status` | switches the project to the git id source (creates or adopts the counter branch, edits the config, never commits) / back to local (claims pending ids first, writes `nextId` back, deletes the clone cache, leaves the branch) / claims the ids allocated offline (pending) / shows source, counter, cache. `id-git.sh` is its sourced library, shared with `allocate-id.sh` and `resolve-config.sh` (`id-sources.md`). |
| `assign.sh <project-dir> <id> [who\|me\|_] [--claim] \| --me <id> \| --mode off\|unassigned\|self` | a task's `assignee` (refused while the mode is off; `--claim` only takes an unassigned task and prints `claim=claimed\|mine\|other`) / the user's own id, kept outside version control and HOME / the project's `assignees` mode. `resolve-config.sh` prints `assignees=` and `me=`, which `list-tasks.sh` takes as `--assignees=` and `--me=` (`commands/assign.md`). |
| `renumber.sh <project-dir> <OLD-ID> [--update <ID>...]` | moves a task to a new id from `allocate-id.sh` (content, `created:`, artifacts, own mentions, `renumbered-from:`); rewrites only the `--update` tasks and prints every other mention as `ref=<ID>:<line>` (`renumber.md`). |

## What the guarantees are

**`allocate-id.sh` is the only path to an id**, and its four properties exist because
parallel sessions genuinely raced and destroyed each other's files:

1. the id is computed inside the call, never from a `nextId` read earlier
2. self-healing — `max(nextId, highest existing file + 1)`, so a lost increment or a
   hand-made file cannot cause a reuse
3. never clobbers — `noclobber` (`O_EXCL`); an existing path is skipped, not overwritten
4. serialised — a `mkdir` mutex in `{tasksDir}/.id-alloc.lock`, stale locks broken after 120s

It stamps `created: YYYY-MM-DD HH:MM` (local time) into every file it writes, `--count` files
included, unless the `--stdin` body already has a `created:` line; it is the only writer of that
date. `TASK_CREATED_NOW` overrides the clock in tests and is validated, never executed.

It also persists the new `nextId` to whichever config `resolve-config.sh` resolved — or, with
`idSource: git`, reserves the numbers first by pushing the remote counter branch and keeps
`nextId` in the clone's cache. A push is a compare-and-swap: every reservation is a distinct
commit (a nonce), never force-pushed, and the task file is written only after it lands.

**`session-active.sh` never requires session-storage.** It is handed `TASK_STORAGE_BIN` and
`TASK_SESSION_ID` by the caller and knows nothing about which plugin provides them. With
neither set it prints `status=unavailable` and exits 0, and `set-status.sh` carries on.

**Membership is the `epic:` field.** `epic-dashboard.sh` joins on it in one `read-tasks.sh` pass,
the same field `/task list <epic>` reads. A `## Sub-tasks` section is prose (`epics.md`).

**`tags` is decoded once.** `read-tasks.sh` turns the field into the canonical `["a", "b"]`
(lowercased, repeats dropped); `list-tasks.sh` and `tags.sh` split that form and never read
the raw YAML.

**Writes are atomic and diff-guarded.** `set-status.sh`, `tags.sh` (both via `task_fm_set` in
`lib.sh`) and `update-epic-index.sh` write a temp file and `mv` it, and skip the `mv` when
nothing changed, so an unchanged file keeps its mtime.

## Tests

```
bash scripts/test/epic-dashboard.test.sh   # epic membership, work order, epic-name resolution
bash scripts/test/health.test.sh           # --mode health and --backlog: the five leads, options, tag, outside git
bash scripts/test/context.test.sh          # context-gather.sh: sections, linked tasks and hubs, quote shapes and noise, narrowing, budget, UTF-8, common words, read-only
bash scripts/test/eval.test.sh             # context-eval.sh: recall against golden cases, baseline
bash scripts/test/list-tasks.test.sh       # every documented /task list shape
bash scripts/test/status-session.test.sh   # status writes, cascade, active-tasks
bash scripts/test/tags.test.sh             # tags decoding, tags= filter, group=tags, tags.sh
bash scripts/test/review.test.sh           # digest, tags.sh candidates, epic hints
bash scripts/test/port.test.sh             # packaging + a standalone copy with no siblings
```
