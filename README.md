# Claude Plugins

**Your project doesn't fit in the context. It doesn't have to.**

Even a small project soon has more docs, tasks and decisions than an AI agent can hold at once, and most
of it has nothing to do with the task at hand. These plugins for
[Claude Code](https://claude.ai/code), Anthropic's coding agent, keep that knowledge as plain files in
your project, arranged so that Claude can see what exists and open only the part it needs.

## Start here: docs-manager

[docs-manager](docs-manager/) is the core: it gathers what the project knows into `docs/`, keeps it in
order as it grows, and gives Claude a map to find its way around.

```shell
/plugin marketplace add vatvit/claude-plugins
/plugin install docs-manager@vatvit-plugins
```

Run `/reload-plugins`, then ask Claude to *survey the existing docs*. It finds what you already have and
shows you a plan; nothing moves until you approve it. For a project that is only starting, begin with [kickoff](#kickoff).

## Plugins

Each plugin works on its own: install one, several or all. The rest of the set covers what happens around
the docs.

| | Plugin | In one line |
|---|--------|-------------|
| **Knowledge** | [docs-manager](docs-manager/) | The project's docs, with a map Claude reads first: indexes, search, link checks, diagrams, reference files |
| | [remote-docs](remote-docs/) | Google Drive and Claude Artifacts in your docs: cards, folder purposes, guarded writes |
| | [kickoff](kickoff/) | One questionnaire to start every project, turned into a charter and a scaffold |
| **Work** | [task](task/) | Markdown task files with a built-in workflow, epics and parallel-safe IDs |
| | [task-roadmap](task-roadmap/) | An abstract Gantt chart of your task set, regenerated when tasks change |
| **Running it** | [crew](crew/) | Several Claude sessions on one working tree and branch without lost edits |
| | [role](role/) | Sessions that work as a specialist, reviewer or art director, and stay one after compaction |
| | [delay](delay/) | Queue slow test suites to run overnight in docker while the Mac sleeps |
| **Helper** | [session-storage](session-storage/) | Key-value storage scoped to one Claude session, cleaned up automatically |

## How they fit together

With docs-manager at the core, three plugins make spec-driven development work, and **the task is
the spec**: task walks
each change from requirements to implementation, docs-manager keeps `docs/` saying how the system
works now, and crew runs several sessions in parallel, each on its own task.

![Spec-driven development with Claude Code: docs-manager keeps the docs, the task is the spec, crew builds tasks in parallel sessions, and reflection updates the docs](docs/images/spec-driven-development.svg)

```
kickoff ──writes──▶ docs/project/ (laid out by docs-manager)  +  task config (task)
task ──task files──▶ task-roadmap (the chart)
task ──optional──▶ session-storage (this session's active tasks)
crew + delay: parallel sessions share one tree; slow suites go to the night
```

Every link above is optional. A plugin reads another's config only when it's there and falls back
to defaults when it isn't.

## What they have in common

- **Your state lives in plain files.** Tasks, docs, the roadmap and kickoff answers are markdown
  or HTML in your repo, so you can grep them, diff them, review them in a PR, and read them
  without the plugin installed.
- **No runtime, no dependencies.** Every plugin is pure `bash` + `awk` (plus `git` where it
  needs one). There's no Node, no Python, nothing to install, and no network calls. Each one runs
  on macOS's bash 3.2 and BSD tools as well as Linux and Alpine/busybox, and its test suite runs
  on both.
- **Nothing runs where it isn't used.** Hooks exit straight away in a project that doesn't use
  their plugin, and nothing runs in the background. The one plugin that runs jobs (`delay`) is
  started by you, and it unloads itself when it's done.
- **Each plugin works on its own.** None needs another, though some pair well (see
  [How they fit together](#how-they-fit-together)).
- **Config is optional.** Every setting has a working default. Where a plugin reads config, it's
  one flat JSON file at the project root, named after the plugin.
- **The project folder is enough.** In a sandbox with no usable home directory (Claude Desktop's
  Cowork, a container), task, task-roadmap, docs-manager, remote-docs, kickoff, crew and role keep everything in the
  project and say so where they fall back: crew names get a project prefix and its slot queue moves
  into the repo, and kickoff's dev-port list does too. `delay` is the exception: it runs jobs on the
  Mac it's installed on, so it can't queue from a sandbox, and it says so.

They grew out of one developer's daily work with Claude Code and are published as a
[plugin marketplace](https://docs.claude.com/en/docs/claude-code/plugins).

## The plugins in detail

### docs-manager

**For:** project knowledge too big for the context: kept in `docs/`, in order as it grows, with a map that
leads Claude to the part it needs.

- **Navigation:** an auto-generated `_index.md` in every folder, listing its docs with
  descriptions taken from their frontmatter.
- **Link checks:** finds broken relative links between docs, and `#anchor` links to headings that
  are gone. Anything git ignores stays out of the generated indexes.
- **Diagrams as text:** a diagram lives in a `*.diagram.md` source and is copied into every doc
  that uses it. It can link to the code and docs it depicts, and it flags itself as *suspect*
  when they change.
- **How-tos** that Claude reads before drawing an ERD, or before trimming `CLAUDE.md` /
  `AGENTS.md` by moving project knowledge into the docs.
- **External reference files:** a PDF, Word, Excel, PowerPoint or OpenDocument file dropped into `docs/external/` gets a
  **card** saying what it holds and where inside it to look, and `check` reports files with no
  card or a stale one.
- **Remote cards** for Google Drive files and Claude Artifacts are listed in the index under *External documents*; the
  remote-docs plugin manages them.
- **Advice:** names docs too large or with too many sections, folders with too many files and weak
  descriptions, and says what to split or regroup; never fails a check. Thresholds live in the folder's
  `_index.md`.
- **Confirmed docs:** `docs.sh verify` records who checked a doc, and the confirmation stops counting once its text
  changes; optional, asked for only in the folders you mark.
- **Find:** `docs.sh find` searches the docs for several words that meet in one section and names the doc
  and the lines to read.
- **Move and split:** `docs.sh move` moves or renames docs and folders, and `docs.sh split` moves the sections of
  a doc that grew too big into docs of their own; both re-point every link. Paths named in code or `CLAUDE.md`
  are listed to fix, or rewritten on request.
- **Legacy projects:** surveys the docs a project already has and, once you approve the plan,
  builds `docs/` from them, keeping git history and links.

Nothing is rendered by default, because GitHub, IDEs and Obsidian already draw fenced diagrams.
[More →](docs-manager/README.md)

### remote-docs

**For:** a team working on Google Drive (and with Claude Artifacts) through Claude: material read from
the docs without being copied into the repo, and written back where each folder allows.

- **Google Drive docs:** with a Drive MCP connected, a Drive doc or folder becomes a remote card saying
  what the file holds and where inside it to look. Claude opens Drive only when the card says the answer
  is there, and says when Drive has a newer version.
- **Claude Artifacts:** an artifact link (a prototype, dashboard or write-up on claude.ai) gets the same
  kind of card, and its share key never reaches a committed file.
- **A purpose per folder:** reference, agreements, collaboration, output, or your own words. It says
  whether Claude reads only, proposes changes, or writes freely, and whether decisions live there.
- **Guarded writes:** Claude re-reads a file before changing it and stops when a teammate changed it
  first; an Office file is converted to Google format on your say-so before any edit. A file Claude
  creates on Drive is a Google Doc (Sheet, Slides), never a `.docx` or `.md` upload, so edits stay
  guarded when several sessions work at once.
- **Decisions never stuck in a draft:** a decision made in working material or an artifact is proposed
  into the doc where decisions live, and `check` reminds you until it is.
- **Cards shared on Drive:** the map of a folder can live on Drive itself, so every teammate's Claude
  reads the same one, and a project without git can keep its docs there.
- **Local-only on request:** private cards can stay git-ignored, and a text copy can be kept for offline
  reading, with a check that says when it falls behind.
- **Fresh enough to trust:** before using Drive material, one cheap query per folder asks Drive only for
  what changed since the cards (at most once an hour, or as each folder sets), and a card behind its file
  is reported. Local copies are searched in the same format as docs-manager's `find`.

Works alone; with docs-manager the cards also appear in its `_index.md` navigation.
[More →](remote-docs/README.md)

### kickoff

**For:** starting every project from the same questions, so nothing important is left unasked.

Ask Claude to *kick off this project*. It walks a branching questionnaire one section at a time.
The questionnaire is generic: it names no language, stack or vendor, and Claude proposes the options
that depend on your answers. Every question has pre-defined options and a default, so a whole
section can be accepted at once, and later questions depend on earlier answers. A quality level
(None, Basic, Standard, Full) sets the generic checks, and each aspect then asks only what to drop
or add. Questions about crew, task and task-roadmap are asked only when they are installed. The
answers are saved in `.kickoff-answers`. From them kickoff generates `docs/project/charter.md`
(overview, goal, scope, non-goals, numbered decisions with their reasons, open questions) and
`docs/project/quality.md`, and sets the project up: a small instructions-only `CLAUDE.md` and the
task config, with a workflow carrying the practices you keep (INVEST, tests first, SOLID, DRY).
A question with a real trade-off, such as the quality level or when backward compatibility starts
to apply, is always asked on its own, never accepted as a default. It also works on an existing project:
it proposes answers from what it finds there, with evidence. Once the docs are written, kickoff asks one
question, what to do next, and creates only the tasks you pick: infra and tooling, features and logic for a
new project, or a review of the legacy code against the answers for an existing one. It also keeps a machine-wide
registry of dev ports. When the E2E tests run in a browser, it asks whether you want an E2E viewer
(each test's last result, a replay of a kept trace, run-and-watch one test) and gives the project the
spec to build it.
[More →](kickoff/README.md)

### task

**For:** keeping a project's work as tasks Claude can create, pick up and finish, with no tracker
outside the repo.

Each task is a `PREFIX-NNN.md` file with YAML frontmatter and a **workflow table**: the steps a
task goes through (context, requirements, tests, implementation, reflection, …) and where it
stands. The table *is* the state. `/task do` reads it and continues from the current step.
Epics group sub-tasks, and `/task do` or `/task finish` on an epic works the whole of it. ID
allocation is atomic and lock-guarded, so parallel sessions never take the same number; opt in to
`idSource: git` and clones on other machines share one counter on the remote too.
Listing is scripted, with filters, grouping, sorting and epic views that collapse closed work.
Every new task records when it was created; the list shows it and `sort=created` orders by it.
Optional tags label tasks across epics, and the list filters and groups by them; Claude can
review the backlog to apply a tag, from a short digest instead of every file.
Teams can opt in to assignees: the list then shows your tasks and the unassigned ones first, and
`/task do` takes an unassigned task for you.
Before work starts, the `context` step reads a short extract of what the register already says: the
user's own words on the topic and in linked tasks and docs, pointers to the rest, related and rejected tasks,
dependencies; `context-eval.sh` measures how many of a project's binding quotes it shows, and how many more it only points to. `/task health` checks that the
statuses of an epic, or of the whole open backlog, still tell the truth.

```
/task create <title>   /task list [filters]   /task show <id>
/task do <id>          /task finish [id]      /task status <id> [status]   /task workflow
/task health [epic]
/task assign <id> [who]
```

Tasks can live in the repo or anywhere you point `.task-config.json` at. [More →](task/README.md)

### task-roadmap

**For:** seeing a task set as a plan: what blocks what, and which chain decides when it's done.

Reads the same task files as `task` (`deps`, `estimate`, `epic` in frontmatter) and renders one
self-contained `roadmap.html`. It schedules tasks by the critical-path method in relative units
(no calendar dates), groups them by epic, outlines the critical path and colours tasks by status.
A hook regenerates it whenever a task file changes. [More →](task-roadmap/README.md)

### crew

**For:** running several Claude Code sessions at once on **one clone and one branch**, without
one session's `git add -A` or `git stash` wiping out another's work.

Sessions opt in with `crew whoami "<name>" [worker|coordinator]`. crew then adds:
- positions: one coordinator, the rest workers; with one worker the coordinator works on a task of its own
  and the worker helps with separate tasks in parallel;
- **one task, one session**: `crew task <ID>` records which task a session works on and refuses one
  another session owns, and `crew status` shows each session's task; to work on a task in parallel,
  split it into sub-tasks first;
- **no commit or push without you**: by default `land` prints the commit for you and you push;
  the coordinator asks you once per project whether the crew may do either;
- `crew status`: one screen showing every dirty path and who owns it;
- each member's role, when it was started with the [role](#role) plugin: the coordinator assigns by it, and every
  message says who speaks;
- hand-off messages with a durable mailbox;
- **holds** on hot-spot files, and a **slot** queue for heavy runs, shared by every repo's crew
  on the machine, with a memory budget and named groups for runs that only clash on memory; a slot
  that can start but does not is passed, and a crew can ignore a named light crew's slots;
- a watchdog that wakes the coordinator once per new finding (a silent member, a long queue wait, a
  stuck slot), and a reminder when it is not running;
- `crew time`: where each session's time went (working, waiting on a run, the queue, a peer, you),
  which the coordinator reviews daily;
- a snapshot before every edit, so an overwritten edit can be recovered;
- **one tree or a worktree per task**: your call per project, asked once, with exceptions per
  task; a task worktree is merged back by the coordinator, and gets your local files linked in;
- guard hooks that deny whole-index git commands (`add -A`, `stash`, `reset --hard`, …).

A session that hasn't joined works as usual, and in a repo with no crew the plugin does nothing.
`crew end` closes a crew when the parallel work is over, and rules that apply only while a crew
runs can live in their own file, shown to members only. Requires git 2.31 or later. [More →](crew/README.md)

### role

**For:** a session that works as a specialist of your project, and is still one after compaction.

Ask Claude to *create a role for this project* and it writes a short `role.md`: the role's zone, where its
word is final, its rules. `bash .roles/start.sh reviewer` then starts a session with that role in the system prompt
and a memory of its own, so one specialist's experience does not leak into another's. A session resumed without its
role is told so. [More →](role/README.md)

### delay

**For:** a test suite too slow to run while you work. Claude queues it, and it runs at night.

Claude can only *queue* a job: a `.sh` script in the project, the docker container it runs in,
and params. **You** approve each (container, script) pair once with `sudo`. The approval pins
the script and the container definition by sha256, and checks them for red flags. **You** set a
daily run window and start the runner on nights with work. Then the Mac wakes from sleep, runs
the jobs inside the project's container (even with the screen locked), keeps the results for the
next Claude session and unloads itself. Params reach the script as plain arguments, never through
a shell. Requires macOS and Docker (OrbStack or Docker Desktop). [More →](delay/README.md)

### session-storage

**For:** remembering small values (the task you're on, a mode, a path) for the length of one
Claude session, even across `/compact`.

A SessionStart hook tells Claude its session id and the storage command. Values are kept per
session and removed when the session ends; anything older than 24 hours is purged. `task` uses it,
when present, to remember which tasks the session is working on. [More →](session-storage/README.md)

## Install

From within Claude Code:

```shell
# 1. Add the marketplace (once)
/plugin marketplace add vatvit/claude-plugins

# 2. Install the plugins you want
/plugin install task@vatvit-plugins
/plugin install task-roadmap@vatvit-plugins
/plugin install docs-manager@vatvit-plugins
/plugin install remote-docs@vatvit-plugins
/plugin install kickoff@vatvit-plugins
/plugin install crew@vatvit-plugins
/plugin install role@vatvit-plugins
/plugin install delay@vatvit-plugins          # then follow delay/README.md: a one-time sudo setup
/plugin install session-storage@vatvit-plugins
```

Choose **User scope** to enable a plugin for all your projects, or **Project scope** to share it
with collaborators. Restart open sessions (or run `/reload-plugins`) to load it.

**Update:** `/plugin marketplace update vatvit-plugins`, then update the plugins from the `/plugin`
menu. Removing and re-adding the marketplace isn't needed, and it uninstalls its plugins. Then:

1. Run `/reload-plugins` in **every open session**; a session not reloaded keeps the old version.
2. Read the **Upgrading** section of each updated plugin's README: what a release needs in a project,
   if anything.
3. In each project, ask Claude to run the plugins' checks ("check the docs", "close the gaps"). They
   report what an update left to do, and each line says how to fix it.

## Development

Each plugin has its own `README.md` (usage), `CLAUDE.md` (design rules and conventions) and a
bash test suite under `<plugin>/scripts/test/`. The suites run on the host and in a `bash:5`
(Alpine/busybox) container, so both BSD and GNU userlands stay covered.

Before a release, `bash scripts/check-descriptions.sh` checks that every plugin's description is
at most 250 characters and identical, with its version, in `plugin.json` and `marketplace.json`,
and that every README has an Upgrading section with an entry for a major release.
Its tests: `bash scripts/test/check-descriptions.test.sh`, on the host or in `bash:5`.

## License

[MIT](LICENSE)
