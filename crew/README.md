# crew

Run several Claude Code sessions on **one working tree, one branch** without losing each
other's edits.

Sessions can talk to each other (SendMessage / ListAgents). crew adds the discipline that makes
that safe:
- positions: one coordinator, the rest workers; with one worker the coordinator works on a task of its own
  and the worker helps with separate tasks in parallel (`status` tells it so);
- one task, one session: the coordinator assigns each task to one session (`crew task <ID> --for
  <name>`), a session takes one with `crew task <ID>`, a task another session owns is refused
  (`--take` hands it over and tells the old owner), `status` shows who is on what, and a task that
  needs several sessions is split into sub-tasks first;
- commits and pushes only as the user decides per project: by default nobody in the crew commits
  or pushes, and the coordinator asks the user once (`committer`, `push`);
- each member's role, its speciality, in `status` and in every message, when sessions are started with the
  role plugin; the coordinator assigns by it ([roles.md](skills/crew/references/roles.md));
- several teams in one crew: a member may have a lead, who assigns its tasks, accepts its work and answers its questions,
  while one coordinator keeps commits and the shared tree ([teams.md](skills/crew/references/teams.md));
- one screen showing who changed what;
- pre-filled hand-off messages;
- guard hooks that stop the git commands which wreck a shared index.

It is runtime-free: bash, awk and git.

## Start a crew

In each session, give it the name its peers use for it in SendMessage. Names must be unique on
the machine, because each repo can run its own crew, so prefer `<repo>-<name>` when several crews run:

```
crew whoami "Max Coordinator" coordinator   # the first session
crew whoami "Ann Worker"                     # each worker
```

`crew` is on the Bash tool's PATH while the plugin is enabled. From then on, SessionStart tells each
session who it is, and exports the session's id so `crew` knows the caller without a prefix:

```
crew myrepo: you are s2 (worker) · committer: coordinator (s1 coordinates) · push: human · guards: deny · crew: s1 coordinator · s2 worker
crew: run crew commands as: crew <command> — start with 'status'; 'help' lists commands.
```

In a repo without a crew, the plugin is silent and adds no tokens.

## Commands

| Command | What it does |
|---------|--------------|
| `whoami "<name>" [worker\|coordinator] [--take]` | join the crew. Spaces are fine and the name must be unique on this machine. `whoami` alone lists the crew |
| `status [--all]` | the crew, the branch vs origin, every dirty path by owner (yours, a peer's, SHARED, unclaimed; an untracked directory is one line unless `--all`), and crew's worktrees with their owner and how far each is from the branch |
| `msg <kind> [--send]` | a ready-to-send message: `handoff` (paths + commit message + test-first proof), `decision` (to record), `status` (progress, nothing to record), `stop`; `--send` also files it in the recipient's mailbox |
| `inbox [--all]` / `inbox --ack <id>` | your unread crew mail, oldest first; hooks tell you after each tool call and hold one stop while mail waits |
| `watch --once` / `watch --wait [--max MIN]` / `watch` | silence watchdog: a session silent past `silenceMin` while it owns work or has a task (waiting in the slot queue is not silence, and neither is the coordinator's own), mail unread too long, stale and stuck slots, this crew's slots waiting past `slotWaitMin`, a time review due; `--wait --max 20` in the background wakes an idle coordinator once per finding, and after 20 quiet minutes once per state of the crew, so an idle night costs nothing, and SessionStart says when no watch runs |
| `time [--since …] [--idle MIN]` | where each member's time went (Claude working, a tool, a process, the slot queue, the shared tree, a peer's decision or work, the user, compaction), from their transcripts and the slot history; numbers only, never transcript text. See [time.md](skills/crew/references/time.md) |
| `config` / `config set\|unset [--user] <key> [value...]` | effective settings, each with the layer it came from; write one key without hand-editing JSON |
| `hold <path...>` / `release <path...> --sha SHA` / `chain <path>` / `who` / `drop` | hot-spot holds; the pre-edit hook denies edits to a file another session holds |
| `hold import <file> [--dry-run]` | coordinator: take the holds of a hand-kept bullet list (`- <path> — <holder> (…)`) when adopting crew mid-project; see [adopt.md](skills/crew/references/adopt.md) |
| `slot run <cpu\|exclusive\|quiet> <min> [--mem GB] [--group G] -- <cmd>` / `slot request\|start\|done\|list\|clear` | the queue for machine time, one for every crew on the Mac: classes, priority, ETAs, stale slots, a memory budget (`slotMemGB`) and named groups; no slot passes an earlier one it competes with, and nothing passes an earlier `exclusive`; one plan for every crew and account; a slot that can start but does not is shown STUCK and passed; `slotIgnoreCrews` stops waiting for a named crew; a member's long wait or overrun is mailed to the coordinator |
| `active` | exit 0 and one line while a crew runs here, exit 1 and silent when not: for scripts and hooks |
| `end [--force]` | coordinator: end the crew (holds, slots and names released, repo back to no crew); refused while a copy or task worktree holds work, or mail is unread, unless the user says `--force`. See [solo.md](skills/crew/references/solo.md) |
| `copy new\|status\|rebase\|remove <name> [--ours <path...>]` / `apply <name> [path...]` | build in a copy (a detached worktree in `.worktrees/`); land with take / 3-way merge / refuse-all, plus an optional `landCheck`. `--ours` keeps a conflict you resolved in the copy. `copy new` also reports, read-only, what in the compose setup stops a second copy running beside the first |
| `tree new\|sync\|merge\|remove <task-id>` / `tree allow\|revoke <task-id>` | worktree mode, when the user chose it (`tree=worktrees`) or allowed it for one task: branch `task/<ID>` and its worktree, bring in the shared branch, the coordinator merges it back; denies stash and other branches inside it. Every new worktree gets links to the local files in `treeLink` and prints the `treeSetup` step |
| `snapshot log <path>` / `show\|diff\|restore <id>` / `prune` | every file is snapshotted before each edit; recover an overwrite |
| `land --msg-file F -- <path...>` / `land prepush` | commit an exact path list under the committer mode; check before pushing |
| `help` | every command |

## Config

Optional. Each key is resolved separately: the project's `.crew.json`, then your
`${CLAUDE_CONFIG_DIR:-~/.claude}/crew.json`, then a default. See
[skills/crew/references/config.md](skills/crew/references/config.md).

**Per account or per machine:**
- Your `crew.json` is **per Claude account**: it follows `CLAUDE_CONFIG_DIR`.
- The session-name registry (`~/.claude/crew/names/`) is **per machine**: SendMessage reaches
  every account's sessions, so every account checks names against one registry.
- The slot queue (`~/.claude/crew/slots`) is **per machine** too: CPU and Docker are the Mac's, so a
  heavy run in one repo makes runs in another repo wait.
- Crew state (holds, snapshots, mail) lives in the repo's `.git/crew/`.

**No usable HOME (a sandbox, Cowork, a container):** crew works from the project folder alone, with no
setup. Joins get a project prefix (`whoami ann` becomes `<repo>-ann`) so names stay unique without the
machine registry, the slot queue moves into the repo's `.git/crew/` (the crew says so once; it is then
not shared with other repos' crews), and the user config layer is unavailable. In `.crew.json`,
`slotScope` (`machine`, the default, or `project`) chooses where the queue lives, and `namePrefix`
(`auto`, `always`, `never`) whether joins get the prefix. Nothing changes for a crew that has a HOME.

**Crew-only project rules** (`crewRules`): a file in the repo with the rules that apply only while
a crew runs, shown to members only. See [solo.md](skills/crew/references/solo.md).

## The rules

The skill carries the full playbook: one tree, one branch, one committer, hot spots,
failing work kept out of the tree, commit at once, queued machine time, push checks and
message habits. See [skills/crew/references/playbook.md](skills/crew/references/playbook.md).

## Testing

See [CLAUDE.md](CLAUDE.md#testing).

## Upgrading

What a project needs after you update to a release. A release not listed here needs nothing beyond
updating and running `/reload-plugins` in every open session. Entries start with the releases of
2026-11-16; for earlier ones, see the git history.
