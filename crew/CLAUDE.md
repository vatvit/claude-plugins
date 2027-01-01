# CLAUDE.md — crew plugin

Guidance for working on this plugin. The repo-wide rules (shell conventions, plugin
independence, how to change a plugin) live in the repo root `CLAUDE.md` and apply here.

## Layout

```
crew/
├── .claude-plugin/plugin.json
├── bin/crew                `crew` on the Bash tool's PATH (a plugin's bin/ is added while it is enabled)
├── hooks/
│   ├── hooks.json          SessionStart + PreToolUse(Edit|Write|MultiEdit|NotebookEdit) + PreToolUse(Bash) + PostToolUse + Stop
│   ├── fast.sh             builtins-only "is there a crew here?" — sourced first by every hook
│   ├── session-start.sh    ~2 lines of context; silent in a repo without a crew
│   ├── pre-edit.sh         holds guard → snapshot → claim (each from its area script, if present)
│   ├── pre-bash.sh         whoami id pick-up → git guard (land area)
│   └── mail.sh             post | stop: unread-mail notice after a tool call, one held Stop per message
├── skills/crew/
│   ├── SKILL.md            positions + non-negotiables + pointer table (keep it under ~120 lines)
│   └── references/         one file per area, read only when that area is in play
└── scripts/
    ├── crew.sh             the one entry point; `help` is built from each script's `# help:` lines
    ├── lib.sh              the ONE place for project/state, config layers, identity, claims, locks, hook decisions
    ├── whoami.sh config.sh status.sh msg.sh active.sh end.sh
    ├── holds.sh slot.sh copy.sh tree.sh snapshot.sh land.sh inbox.sh watch.sh task.sh lead.sh time.sh one area each: functions when sourced, CLI when executed
    ├── time.awk            crew time's transcript reader and report (events | sort | report)
    ├── compose-report.awk  copy new's read-only Docker report (compose_report in lib.sh; fixtures in test/compose/)
    ├── status.d/  msg.d/   per-area parts, so adding an area never edits status.sh / msg.sh
    └── test/               helpers.sh, run.sh, <area>.test.sh, Dockerfile (bash:5 + git + gawk + mawk)
```

## Design rules (don't regress these)

- **No crew, no cost.** Every hook exits early unless `<git-common-dir>/crew/` exists. In a repo
  without a crew the plugin prints nothing and adds no tokens. A crew starts with the first
  `whoami` and ends with `crew end` (PLUG-075), which removes that state again; `crew active` is the
  same test for scripts (`crew_active`). `end` refuses while a crew worktree holds work (`crew_trees`
  in tree.sh, also what `status` lists) or mail is unread, and never deletes a worktree; `--force`
  is the user's word.
- **State lives in `<git-common-dir>/crew/`**, except what guards the machine (below). Every
  session on the tree shares it, it is never committed, and it needs no `.gitignore` entry. Every
  mutation goes through `with_lock` (`with_lock_at` for a lock in another dir) and `replace_file`
  (temp + `mv`).
- **Crew-only project rules are crew's to show (PLUG-076).** `crewRules` names a file in the tree;
  `crew_rules_print` shows it to a member on join and at SessionStart, never to a non-member, so a
  project's rules for crew mode cost a solo session nothing.
- **`ROOT` is the main tree, even from a linked worktree (PLUG-065).** `crew_try_init` reads
  `--show-toplevel --git-common-dir --git-dir` in its one `rev-parse`: `CREW_TREE` is the tree the
  session stands in, and `ROOT` is the main tree whenever the common dir is a `<main>/.git`. So a
  command run inside a copy acts on the shared tree and its crew, as from the root.
- **A copy is a detached worktree in `.worktrees/<repo>-<name>` (`CREW_WT`, `crew_wt_dir`).** Its
  meta is `crew-copy` in the copy's own git dir, so a pre-2.1 clone copy still works by path. The
  first copy runs `crew_wt_ignore`: `/.worktrees/` is appended to `.gitignore` only when
  `git check-ignore` says nothing ignores it yet, and left uncommitted. The pre-edit hook skips
  `.worktrees/*` (a copy is private), and `copy remove` refuses while the copy holds anything neither
  the tree nor a commit since its base has (`copy_verdicts`, the one test for `remove`, `status` and
  `end`; PLUG-109: comparing with the tree alone kept every landed copy the tree changed again since). A
  change that landed with other edits is in no commit whole: `copy_merged` runs `resolve3` (the one merge rule)
  of base, copy and tree, and the tree coming back unchanged, exec bit included, is the proof (PLUG-170).
  Tests make worktrees only in their `mktemp -d` fixtures.
- **The exec bit travels with a copy's change (PLUG-158).** `apply` and `rebase` compare content with
  `resolve3` and the bit with one 3-way rule (`x_want`: the copy's bit when the copy changed it against its
  base, else the tree's), and set it with `set_x` after every write, because `cp` onto an existing file keeps
  the target's mode. A change that touches only the mode is `mode`: counted as taken, never "already there",
  and `undo_writes` puts the old bit back. `copy_verdicts` and `copy_landed_in` compare the bit too, so
  `copy remove` refuses a copy whose only change is an unlanded `chmod`. Before this, a night run failed with exit 126 on a script whose
  `chmod +x` apply had dropped.
- **Task worktrees are the user's choice (PLUG-066).** `tree` (project layer only) is `shared` until
  the user says `worktrees`; `tree_policy_note` reports it undecided, beside `git_policy_note`.
  Under `shared`, `$STATE/tree-allow` holds the user's per-task exceptions. `crew_wt_add` is the
  ONE way crew makes a worktree (copy and tree), and the record `crew-copy` carries `task=<ID>` for a
  task worktree. The git guard finds that record with `crew_wt_task` on the session's tree (or
  `git -C`) and then applies the worktree rules instead of the shared-tree ones.
- **A new worktree is made ready in one place (PLUG-067).** `crew_wt_ready` runs after every
  `crew_wt_add`: it links the `treeLink` paths from the main tree (data: `crew_link_ok` refuses
  absolute paths and `..`, at `config set` and again at runtime; a tracked path is never replaced),
  prints `treeSetup` without running it, then runs `compose_report`. `crew_link_filter` keeps those
  links out of "dirty" (`crew_wt_dirty`) and out of a copy's changes, so they never block a
  `sync`, `remove` or `apply`.
- **crew never writes to a project's Docker setup (PLUG-068).** The folder name makes each copy its
  own compose project; `compose_report` only reads `docker compose config --no-interpolate` and
  names what defeats that. It is silent without a compose file or docker, so the suites never call
  a real docker: `docker.test.sh` puts a stub on `PATH`.
- **Name vs display name.** Peers address a session by its SendMessage name, which may contain
  spaces. crew keeps that as `display=` and keys everything by `name_for` (the name itself when it
  is valid, else a lowercase slug), so `PLUG-W1` stays `PLUG-W1` and `Max Coordinator` becomes
  `max-coordinator`. Messages show display names, and `CREW_AS` accepts either form.
- **Membership is opt-in; a non-member works as usual (PLUG-055).** Only `whoami` joins. SessionStart
  never auto-joins (that was PLUG-042, reversed), because not every session on a repo belongs to its
  crew. The guards key on `NAME`: a session with none gets no git guard and no holds or hot-spot
  denial, only snapshots and claims. A member of a crew with no coordinator is told how to take the
  position, never sent to hand off to nobody.
- **Commits and pushes are the user's call, per project (PLUG-057).** The defaults commit and push
  nothing: `committer=human-approved` and `push=human`, the guard denying every member's push.
  `git_policy_note` (lib.sh) is the one test for "not decided yet" (neither layer sets the key);
  `status` and the coordinator's SessionStart line print it, and the skill makes the coordinator
  ask the user. A crew installed from the marketplace must never commit or push on its own.
- **One task, one session (PLUG-060).** Two sessions on one task cannot know which part of it is
  built, so a task in progress has one owner, and parallel work means separate tasks (the task
  plugin's sub-tasks). The words follow: crew speaks of tasks and changes, never of "slices", which
  read as pieces of one task shared out. `wording.test.sh` keeps the word out and the rule stated.
  The owner is `task=` in `sessions/<name>` (PLUG-061), set by `task.sh` only (`task_assign`, under the
  sessions lock; `tree new` calls it too) and kept across a re-join; `task_owner` finds it and
  `crew_line` shows it, so status, SessionStart and whoami agree. A task another session owns is
  refused, never shared; `--take` moves it and mails the old owner. Silence is not leaving: a silent
  owner keeps its task until it leaves or the coordinator hands the task over.
- **A one-worker crew is allowed; its coordinator works (PLUG-154).** Crew size changes during a run,
  and the guards protect two sessions as much as five, so nothing blocks or warns about one worker.
  The coordinator may own a task under the worker rules (no guard exempts it). `working_note` (lib.sh)
  is the one test for the hint — coordinator, no task, exactly one worker — shown by `status` and
  SessionStart. Guidance, not a mode: no config key.
- **Position and role are two things (PLUG-221).** Coordinator/worker is a *position*, in every text; the stored key
  stays `role=`, so a running crew survives the update. A *role* is the member's speciality from the role plugin, read by
  `role_get` from `<git common dir>/role/sessions/<sid>`. It is a data contract: crew works the same without the plugin.
  `head_of` is the one way to start a message, and `crew_line` the one members' line, so a role shows everywhere at once.
- **Leads are an overlay on one crew (PLUG-222).** `lead=` in `sessions/<name>`, written by `lead.sh` (and carried by `whoami`);
  `boss_of` (lib.sh) is the one answer to "who assigns, accepts and answers", and returns the coordinator when nobody has a
  lead, so a crew without leads is unchanged. No nested crews: the tree is shared. At most lead → worker-lead → worker.
  The coordinator keeps git, holds, slots and the only `watch`. A lead is never derived from a role, and `role` knows
  nothing of leads. The rules live in `references/teams.md` only; `roles.md` and the others link to it.
- **Waiting for a member is not silence (PLUG-222).** `watch_waiting` follows whom a silent member waits for (its open
  `msg ask` in the mail files, a lead's people with a task). `lead=` stays out of `watch_sig` and `watch_state`. The test to keep:
  the same events wake a coordinator no more often with leads than without (`watchlead.test.sh`).
- **A crew name is the identity.** Holds, slots and claims are all keyed by name. The Claude
  session id only maps a hook payload to a name (`sessions/<name>`: `sid= role= since= display=`, and `task=`, `lead=` when set).
  Scripts learn the caller via `caller_name`, which takes `CREW_AS` (a name or a display name) when it
  is set, and otherwise `CREW_SID`. SessionStart exports `CREW_SID` through `CLAUDE_ENV_FILE`, the
  preamble Claude Code runs before every Bash command. It is documented for SessionStart hooks, not
  explicitly for plugin hooks; it works for crew's (checked live, PLUG-040). When the file is absent
  SessionStart teaches the `CREW_AS=<name> crew` form instead. `bin/crew` puts the command on PATH.
- **Per account vs per machine** (the repo rule in the root `CLAUDE.md` Config convention):
  - The user config `crew.json` is per account. It follows `${CLAUDE_CONFIG_DIR:-~/.claude}`.
  - `CREW_HOME` (`~/.claude/crew`) is per machine and deliberately ignores `CLAUDE_CONFIG_DIR`. It
    holds the name registry (SendMessage spans accounts), the slot queue (PLUG-074: CPU and Docker
    are the machine's, so every crew on it queues together) and the `ended` log.
  - `core.test.sh` asserts both; `crosscrew.test.sh` the shared queue.
- **The project folder must be enough (PLUG-119).** Nothing expands a bare `$HOME` (`set -u` aborts on it),
  and `CREW_HOME`'s content is used only after `crew_home_ok` (the one test: the dir and a temp file in it
  can be made; a set `$HOME` proves nothing). Without it: the name registry is dropped (`reg_set/get/drop`
  are no-ops, `reg_live` is "the session file is in `$STATE/sessions`"), joins get a project prefix
  (`name_prefix`: `<crewId>-`, applied to the typed display so peers addressing the display get it too;
  a member already in keeps its name, which is the upgrade rule), the queue moves to `$STATE`
  (`slot_scope`, `slots_dir`, said once per crew in `$STATE/slot-scope-said`), `ended` is not written and
  `config set --user` says it needs a usable HOME. Prefix over hash because peers type these names.
  Project keys `slotScope` (`machine` default | `project`) and `namePrefix` (`auto` | `always` | `never`).
  `slot.sh` locates its files with `slot_paths`, called when sourced with a STATE or by `crew_try_init`.
  `home.test.sh` runs HOME unset / under a plain file / uncreatable, and new code on old-format state.
- **Slots are machine-wide by default, decisions stay per crew.** One file, `$CREW_HOME/slots` (`$STATE/slots`
  with `slotScope: project` or no usable HOME), under its own
  lock; the row carries the owner's crew id for display. `slots_plan` adds `ours` (field 15), the one
  place that says whether a slot is this crew's: `release`, `slot clear` / the push hold and `watch`
  act only on this crew's. A slot whose owner is no longer `reg_live` is reaped under the lock by the
  next request, start or listing, so a vanished crew never holds the machine.
- **Names are unique on the machine, not just in the crew.** SendMessage addresses sessions
  machine-wide, and several crews (one per repo) can run at once. `whoami` checks
  `~/.claude/crew/names/<name>` (`CREW_HOME`) and refuses a name a live session of another crew
  holds. An entry is live while that crew's `sessions/<name>` still has the same sid (`reg_live`, the
  one liveness rule, also for slots); a stale one is taken over silently. Every message and the SessionStart line carry `[<crewId>]`.
- **Nobody types a session id.** The pre-bash hook sees the session id of the
  `crew.sh whoami <name>` call and leaves it in `<git-common-dir>/crew-pending/<name>` for `whoami.sh` to bind. It is outside `crew/` on purpose:
  a join that never completes must not switch crew on for the repo and put peer sessions under the guard.
  `--sid` is the fallback for when the hooks are not installed.
- **Area scripts are dual-use.** `holds.sh`, `slot.sh` and the rest define functions when
  sourced (by hooks and other scripts) and run their CLI when executed (`is_main`). Hooks load
  them with `load_area`, so a missing area degrades instead of failing.
- **Guard hooks deny**: the repo's one exception to "hooks never block", with its why, is in the
  root `CLAUDE.md` (Shell Conventions). Here: the denial is `hook_block` (lib.sh), and nothing else
  emits a `permissionDecision`.
- **Hooks pay nothing where there is nothing to do.** They run on every Bash call and every edit,
  in every repo. `hooks/fast.sh` reads the payload with `read` and walks up to `.git` with pure bash.
  With no `crew/` there, the hook exits without a single fork. pre-bash also exits early unless the
  payload names a guarded git subcommand or `whoami`. Measured: 47 → 3 ms per Bash call. Keep any new
  hook logic behind these checks.
- **Config is parsed once per process.** `crew_try_init` runs one `git rev-parse` (it needs git
  2.31 or later for `--path-format=absolute`) and one awk pass over both config files into `CREW_CFG`.
  After that, `cfg` forks nothing. The pre-edit hook reads config several times per edit, and this
  took it from ~95 ms to ~50 ms. Never read a config file directly anywhere else.
- **lib.sh owns the one EXIT trap.** It drops a lock left by a dying process and then runs
  `CREW_ON_EXIT` (for example, `slot run` releasing its slot). A script that sets its own `trap … EXIT`
  silently disables both, so it sets `CREW_ON_EXIT` instead. That includes tests that source `lib.sh`.
- **The queue never lets a slot pass an earlier one it competes with (PLUG-096, PLUG-090, PLUG-101).** Shortest-first
  alone starved a long `exclusive` behind a stream of short `cpu` slots, then behind shorter `exclusive` ones.
  `_slots_no_pass` is the one rule: anything vs an earlier `exclusive`/`quiet` one, two slots that declare memory
  under the budget, two of one group.
  Memory and group live in fields 11-12 of a slot row and 16-17 of `slots_plan`, after the five computed
  fields, so readers of 11-15 never see the row grow; the budget is field 13, the flag 18-19.
- **One plan for every viewer (PLUG-102).** `slots_plan` and `_slots_no_pass` read only the queue: the budget
  is `slots_budget` (row field 13, the requester's `slotMemGB`, max over the queue), never `cfg slotMemGB`. A
  per-account budget let two accounts' waiters each see the other's slot first, and the machine stood still for
  nine hours. The one deliberate per-crew input is `slotIgnoreCrews` (PLUG-104), which only removes waiting.
  As a backstop for views that still differ (an older crew version), a startable slot whose waiter's note in
  `$SLOTS.wait` is newer than the last event in `slots.log`, or that saw no event for `slotStuckMin`, is
  `stuck` (field 18) and holds nobody back.
- **Every slot event is history (PLUG-097).** `$CREW_HOME/slots.log` gets one line per request, start, finish
  and reap, under the slots lock; `crew time` splits a `slot run` into queue and run with it, and `watch`'s
  review reminder sums this crew's queue waits from it.
- **`crew time` reads transcripts and prints numbers only (PLUG-097).** It finds them by every session id a
  name has had (`$STATE/sids`, appended by `whoami`) and must never print transcript text: the test plants a
  secret and checks it stays out. JSON is read without a parser (time.awk's header says how); a format
  change in Claude Code shows up as a category falling to zero, so check a real run after an upgrade.
- **Git's index lock is waited on, never removed (PLUG-092).** `wait_index_lock` (land.sh) is bounded by
  `lockWaitSec`; `copy apply` reaches it through `load_area land`.
- **`status` collapses an untracked directory (PLUG-091)** with `git status -unormal`; `dirty_owned` and
  `dirty_paths` still expand with `-uall`, so `land`, `watch` and `my_dirty` see every file.
- **A finding wakes `--wait` once (PLUG-103).** Its memory is `$STATE/watch.reported`, which outlives the run
  and drops a key once it clears; the loop keeps its per-run memory. A member waiting in the queue or running
  its own slot within the estimate is waiting, not silent (`watch_waits`). A loop or `--wait` leaves
  `$STATE/watch.pid`; `watch_off_note` is the one test SessionStart and `status` use (PLUG-105).
- **A wake must carry something new (PLUG-217).** Each one makes the coordinator re-read its whole context, twice.
  So the `--max` heartbeat fires once per `watch_state` (remembered in `$STATE/watch.beat`; the minutes count from the
  last change), the coordinator's own silence is no finding (the wake ended it, so it came back every `silenceMin`),
  and a silence stays the same one while `watch_kept` says so: same `watch_sig`, no activity later than
  `WATCH_ANSWER_MIN` after the report. That last limit matters: without it a worker that worked on and then stalled
  over the same files would never be reported. A new finding whose own wake can clear it needs the same care.
- **Silence is measured, not guessed.** Every tool call bumps `<state>/seen/<sid>` (fast.sh: `crew_fast_seen`,
  a redirection on a builtin, so no fork), and `watch.sh` reads its mtime. From a copy or a task worktree too:
  `crew_fast_skip` follows the worktree's `.git` file to the common dir, still with no fork. Before PLUG-218 such a call
  stamped nothing, so members working in copies were reported silent, each time at the cost of a coordinator's wake. A session counts as silent only
  while it owns something (hold, slot, claimed dirty path) or has a task. An idle session with neither is just idle.
  The stale-slot rule lives once, in `slots_plan` (field 14); `slot list` and `watch` both read it.
- **Mail is a file before it is a message.** `msg --send` files a copy under `<state>/mail/<name>/`,
  and the mail hooks repeat the notice until it is read. They find "no mail for me" without a fork:
  sending leaves `<state>/unread/<sid>` for the recipient (fast.sh: `crew_fast_unread`), and the slow
  path removes a stale marker. `whoami` and SessionStart re-arm it for a session's new id.
  `mail_msg` is the one test for a message: never the `<id>.tmp.<pid>` a sender writes before its rename,
  and a reader treats a listed message that has gone (read meanwhile) as gone, never as an error (PLUG-108:
  `watch --wait` died on one and stopped guarding the crew).
- **Claims are advisory.** The pre-edit hook records which session touched which path. A path
  written another way (Bash, a generator) shows as *unclaimed* in `status`, which is the point:
  `status` surfaces it instead of guessing.
- **Scripts do the mechanics, the skill does judgement.** Before adding prose to the skill,
  check whether a script could print the answer instead. That is how `status`, `msg` and the
  denial texts came about.

## Testing

The runner runs 4 suites at a time (`CREW_TEST_JOBS`), so a suite keeps everything in its own `$TMP`.

```bash
bash crew/scripts/test/run.sh                                   # host: bash 3.2 + BSD userland, each awk it has
docker build -t crew-test crew/scripts/test                     # once: bash:5 (Alpine/busybox) + git + gawk + mawk
docker run --rm -v "$PWD":/w -w /w crew-test bash crew/scripts/test/run.sh   # default, gawk, mawk, busybox awk
```

**Run both.** The plain `bash:5` image has no git, and every crew script needs it, hence the
Dockerfile. Hooks are tested by piping a JSON payload into them (`helpers.sh: payload, hook`).
`join` goes through the real path, so the hook leaves the id and `whoami` binds it. The suites
never read the real `~/.claude/crew.json` (`CREW_USER_CONFIG` points into the fixture).

What the suites cannot prove: that Claude Code honours the `permissionDecision: deny` JSON, injects
SessionStart stdout and PostToolUse `additionalContext`, and runs the `CLAUDE_ENV_FILE` preamble for a
plugin hook. Check them by hand once per Claude Code upgrade, in a session started *after* crew was
installed (a plugin installed mid-session has no hooks in that session), in the repo the session runs
in (the Bash tool returns to it after every call, so a scratch repo cannot host the check):
`crew whoami <name>` binds without `--sid`; `git add -A -- <no such path>` is denied with crew's reason
(`--dry-run` is let through on purpose, and a no-match pathspec stages nothing if the guard fails);
a Write to a path another member holds is denied naming the holder; a `msg --send` to yourself shows
the unread notice after the next tool call, and ending the turn with it unread is held by Stop; `crew active` names you with no `CREW_AS`. Then
`whoami --leave <name>`.

Last checked: Claude Code 2.1.307, crew 2.2.0 (2026-10-24, PLUG-040) — all of the above, plus the
SessionStart line after `/compact` and the Stop hold with unread mail.
