# CLAUDE.md

This file provides guidance to Claude Code when working in this repository.

## What This Is

A multi-plugin collection for Claude Code. Each plugin lives in its own sub-directory with its own CLAUDE.md, hooks, scripts, and skills.

## This Repo Is Public

Everything committed here is published, and the history is not rewritten to take a slip back: a pushed
mention stays public. **Be very careful.** Never name the user's other projects, clients, people, sessions
or accounts anywhere in this repo — tasks, docs, tests, fixtures, comments, commit messages. That includes
names hidden in **paths and identifiers**: a config dir, a container, a branch, a folder (a second account's
`~/.claude-<name>` once leaked this way into two task files). Describe an incident generically ("another
project", "a second account") and use neutral example names. Before a commit, read the diff for such names.

A pre-push hook backs this: `bash scripts/check-push-leaks.sh install` once per clone. It refuses a push whose
new commits (message, author, paths, added lines) match the local deny list `.git/push-deny`, one regex per
line. The list is never committed, since it names the words. A refused push is fixed by rewriting the
unpushed commits, never by `--no-verify`.

## Repository Structure

```
claude-plugins/
├── .claude-plugin/
│   └── marketplace.json      ← marketplace registry (name: vatvit-plugins)
├── task/                    ← plugin: markdown task management (/task)
├── session-storage/           ← plugin: session-scoped key-value storage
│   ├── .claude-plugin/
│   │   └── plugin.json
│   ├── hooks/
│   ├── scripts/
│   ├── skills/
│   ├── CLAUDE.md              ← plugin-specific guidance
│   └── README.md              ← plugin-specific docs
├── docs-manager/              ← plugin
├── remote-docs/               ← plugin
├── task-roadmap/              ← plugin
├── delay/                     ← plugin
├── crew/                      ← plugin
├── kickoff/                   ← plugin
├── role/                      ← plugin
├── .tasks/                    ← this repo's own task files (NOT a plugin; local, not in git)
├── docs/                      ← this repo's own docs (NOT a plugin): README picture, user guides + PDF build (docs/guides/building.md)
├── scripts/                   ← repo tooling (release checks), NOT a plugin; no plugin sources it
├── .task-config.json          ← task skill config (tasksDir, prefix; local, not in git)
├── CLAUDE.md                  ← this file (repo-level)
├── README.md                  ← repo-level overview
└── LICENSE
```

**A top-level directory is not automatically a plugin.** Plugins are exactly the
entries listed in `.claude-plugin/marketplace.json`; anything else at root is ignored
by the plugin system. `.tasks/` is this repo's task storage — never add it to the
marketplace, and treat `tasks` / `.tasks` as reserved directory names.

## Plugins

| Plugin | Directory | Description |
|--------|-----------|-------------|
| task | `task/` | Markdown task files with an embedded workflow table, epics, and parallel-safe ID allocation |
| session-storage | `session-storage/` | Session-scoped key-value storage with auto-cleanup |
| docs-manager | `docs-manager/` | Docs-as-product: auto `_index.md` navigation, link checks, conventions |
| remote-docs | `remote-docs/` | Google Drive files and Claude Artifacts kept in `docs/` as remote cards: attach, refresh, local copies |
| task-roadmap | `task-roadmap/` | Abstract-Gantt roadmap from a markdown task set, auto-regenerated on task changes |
| delay | `delay/` | Queue approved per-project jobs (autotests) for the user's run window; user-started runner wakes the Mac, runs them in docker, unloads itself |
| crew | `crew/` | Several Claude sessions on one working tree and branch: coordinator/worker playbook, identity, status by owner, hand-offs, guard hooks |
| kickoff | `kickoff/` | New-project questionnaire: branching questions with options and defaults, answers recorded in the project, charter generated from them |
| role | `role/` | Sessions started as a project specialist: role in the system prompt, own memory, warning when resumed without it |

## Shell Conventions

Every plugin here is pure bash + awk with no language runtime. These are hard
constraints, not preferences — a plugin that breaks them breaks on someone's machine.

- **Target bash 3.2.** That is the system bash on macOS, and `#!/usr/bin/env bash`
  does *not* avoid it — it resolves to 3.2 there too. So **no associative arrays
  (`declare -A`)**, no `globstar`, no `${var^^}`. Indexed arrays (`declare -a`) are fine.
  And no `case` inside `$( )`: bash 3.2 reads a pattern's `)` as the end of the substitution
  and fails with a syntax error, *for the whole script*. Put the code in a function and call
  that inside `$( )`. Found in task 1.6 (PLUG-125), in `resolve-config.sh`.
- **Plumbing commits that act as a lock need a nonce.** Two clones that `commit-tree` the same
  tree with the same parent, message and author in the same second produce one *identical*
  commit, so the second `push` is a no-op success and the compare-and-swap is gone. Found in
  task 1.6 (PLUG-125), where both clones received the same id.
- **Both BSD and GNU userland.** No GNU-only flags in shipped code.
- **Never `sed -i` in shipped code** — `-i ''` is BSD-only, bare `-i` is GNU-only.
  Write via temp file and `mv`, which is also what makes writes atomic.
- **Diff-guard every write.** Compare before `mv` so an unchanged file is never
  touched; this is what makes the generators idempotent.
- **Shebang is `#!/usr/bin/env bash`, never `#!/bin/bash`.** On Alpine — the usual
  container target — bash is at `/usr/local/bin/bash` and `/bin/bash` does not exist, so a
  hardcoded shebang fails with `bad interpreter`. It bites only when one script *execs*
  another directly rather than being run as `bash script.sh`, which is why it can sit
  unnoticed for a long time: found in the task plugin the first time its suite ran in the
  container, where `allocate-id.sh` execs `resolve-config.sh`.
- **Passing multi-line text to awk:** use a temp file read with `getline`, never
  `awk -v` (which cannot carry newlines).
- **awk portability traps** (found in kickoff 0.1.0, each by only one of the two test targets):
  `a[++n] = "x" n` evaluates the two sides in different orders on BSD awk and busybox, so increment
  in its own statement. And a non-ASCII character (`★ ≠ · §`) is one char in gawk but several bytes
  in busybox/mawk, so strip it with a pattern, never a `substr` offset. And a backslash in a `gsub`
  *replacement* is read differently by busybox than by gawk and BSD awk, so escape with a character loop.
  And macOS awk cuts `substr` by bytes while its `tolower` rejects broken UTF-8: `tolower(substr(s, 1, n))`
  aborts when the cut lands inside a multibyte character. Lowercase whole strings and compare with `index`.
  A regex match (`~`) against such a cut aborts too (`towc: multibyte conversion failure`): a byte-wise walk
  compares characters with `==` and runs under `LC_ALL=C` (docs-manager `AWK_FM_COMMENT`, PLUG-140).
  To *count* characters, run under `LC_ALL=C` and subtract the UTF-8 continuation bytes:
  `t = s; n = gsub(/[\200-\277]/, "", t); length(s) - n` gives one count on BSD awk, gawk, mawk and busybox,
  where `length` alone is bytes on some and characters on others (docs-manager `AWK_CHARS`, PLUG-180).
  And `$1 == id` compares *numerically* when both sides look like numbers, which a hex ID can: busybox
  reads `75e763` and `7e1794` as infinity, so they are equal, and every awk reads `010` as `10`. Compare
  an id, name or path as `($1 "") == id`; leave a bare `==` only for integers meant as numbers (ports,
  sequence ids). Found in delay 2.1 (PLUG-015) as a 1-in-60 test flake, then in crew holds and kickoff
  ports (PLUG-085).
  And gawk 5.3 aborts (`fixtype: expected Node_val: got Node_var`) on reading an array element that an
  earlier call created by passing it, absent, to a function: `f(V[id, "priority"])` for a task with no
  priority. Pass a field a record may lack as a value, `f(V[id, "priority"] "")`. Found in task's epic view
  (PLUG-206), then in kickoff's questionnaire (PLUG-211). Every plugin with awk has a test runner that runs its
  suites under gawk, mawk and busybox awk in turn, and fails a suite whose output shows an awk abort.
- **Hooks always `exit 0`** and never block the tool call that triggered them, with one deliberate
  exception: crew's guard hooks deny (a JSON `permissionDecision`, still exit 0), because a warning
  arrives after `git add -A` has already staged a peer's files; `hookMode=warn` turns them off. A hook that reports
  something writes to stderr — so never wrap a hook body in `2>/dev/null`, which silences the one
  thing it exists for.
- **Never assert on `diff` output shape in tests.** busybox `diff` (Alpine, the usual container
  target) defaults to *unified* format while BSD and GNU default to *normal* format, so a test
  grepping `^>` or `^+` passes on one target and fails on the other. Use `diff -q` for exit status,
  or compare content directly.
- **Never `cmd | grep -q` under `pipefail` in tests.** `grep -q` exits on the first match, the
  writer gets SIGPIPE, and `pipefail` turns the match into a failure, but only when the output is
  big enough. Capture first (`out="$(cmd)"; echo "$out" | grep -q …`). Found in delay 1.0.0, where
  two `list` checks failed on the host for exactly this reason.
- **Dates: BSD `date -j -f FMT` fills every field missing from FMT with the *current* value**,
  seconds included, so `-f "%Y-%m-%d %H:%M"` returns a different epoch each second. Always parse
  with explicit seconds. Try BSD (`date -j -f`, `date -r <epoch>`) first, then fall back to
  GNU/busybox (`date -d`, `date -d @<epoch>`), and keep both in one helper.
- **File mtime: `stat -c %Y` first, then `stat -f %m`.** BSD `stat -c` fails cleanly, but busybox `stat -f`
  is filesystem status: it prints a screenful to stdout *and* fails, so a BSD-first `||` chain captures
  junk. Found in crew 1.2 (PLUG-045), where every docker watch check failed; `with_lock` had it latent.
- **Sort bytewise: `LC_ALL=C sort`, through one helper per plugin.** A bare `sort` follows the user's
  `LC_COLLATE` (`a` before `B` under `uk_UA.UTF-8`, after it under `C`), so its order in a stamp, digest or
  generated listing differs per machine. musl collates bytewise, so only a host run with a UTF-8 locale can
  catch it; each plugin's suite therefore also greps its shipped scripts for a bare `sort`. Found in docs-manager
  2.2.2 (PLUG-185), applied to every plugin in PLUG-191. awk's string `<` is the same trap: macOS awk
  compares by `LC_COLLATE`, so an awk that orders strings runs with `LC_COLLATE=C` and the user's `LC_CTYPE`
  kept (task's `ccoll`); found in task's list renderer, whose `sort=created` and tag groups were wrong on the host.
- **Never bake an absolute path into a value that gets committed.** A digest, cache key or stamp
  containing a checkout path computes differently on every machine, so it always mismatches and the
  check it guards becomes noise people learn to ignore.

When a map is needed, don't hold it in bash: have awk emit tab-separated typed
records and read them with `while IFS=$'\t' read -r`.

## Adding a New Plugin

1. Create a new directory at root level (e.g., `my-plugin/`)
2. Add `.claude-plugin/plugin.json` inside it
3. Add entry to `.claude-plugin/marketplace.json` plugins array with `"source": "my-plugin"`
4. Add hooks, scripts, skills, CLAUDE.md, README.md as needed
5. Add a row to the Plugins table above
6. Add a row and a section to the root `README.md`, which the public reads first (it once listed four of seven plugins).
   Its shape is decided (PLUG-215): one headline on the shared problem (a project doesn't fit in the context), docs-manager
   as the place to start, the other plugins in the table by role. Put the new row in its role group; don't add a second lead.
   Claim no number there that has not been measured

Hooks are auto-discovered at `<plugin>/hooks/hooks.json` — `plugin.json` does not
declare them.

## Plugin Independence

**Every plugin must work standalone and in any combination with the others.** A plugin
ships as its own directory and cannot assume a sibling is installed.

- **Never source another plugin's file**, and never add a `lib/` at repo root. Each
  plugin keeps its own `scripts/lib.sh` for what more than one of *its* scripts needs.
- **DRY applies within a plugin, not across plugins.** Two plugins each carrying a small
  JSON-reading helper is the correct outcome, not debt. The duplication to eliminate is
  the second copy *inside* one plugin.
- **Shared config data is fine; shared code is not.** A plugin may read a key out of a
  file another tool owns — `task-roadmap` reads `tasksDir` from `.task-config.json` —
  provided it has a working default when that file is absent. It degrades, never fails.
- **Prove it**: copy the plugin directory somewhere with no siblings and no repo root,
  and run its test suite there.

### Config convention

No plugin requires a config file. Where one is supported it is a flat JSON object at the
project root named for the plugin (`.task-roadmap.json`), read with the plugin's own
`json_str`, and every key is optional with a working default. A plugin may add a **user layer**
(`${CLAUDE_CONFIG_DIR:-~/.claude}/<plugin>.json`) resolved per key, project first: crew does, and keeps the keys that
only make sense per project (branch names, paths) out of it.

**Per account or per machine — decide which, per file.** The user runs several Claude accounts on one
machine; Claude Code sets `CLAUDE_CONFIG_DIR` for a non-default one.
- **Per-account** data (the user's preferences, the user layer above) lives in
  `${CLAUDE_CONFIG_DIR:-~/.claude}`, so each account keeps its own. `task` resolves it this way.
- **Machine-wide** state (anything that guards a resource of the machine — ports, Docker, the
  session-name registry, the run window) lives in `~/.claude/<plugin>/` and deliberately ignores
  `CLAUDE_CONFIG_DIR`, because two accounts sharing one Docker must see each other. crew's home
  (the name registry and the slot queue every repo's crew shares) and delay's home are this kind.
- **Per-project** state lives at `$(git rev-parse --git-common-dir)/<plugin>/`, or `<project>/.<plugin>/` outside
  git. It stays inside the project folder, is never committed, and is shared by every worktree. crew's `.git/crew/` is this kind.

**Without HOME: the project folder must be enough.** Every plugin except delay and session-storage, which are
host-bound by design, must work when HOME is unset, missing, read-only or a sandbox's throwaway home (as in
Claude Desktop's Cowork VM). Decided in epic PLUG-117; the reasoning is in PLUG-111.
- **HOME is usable only if the plugin can write there.** Test it by creating the plugin's own dir and a temp file in it,
  once per run, through one helper in the plugin's `lib.sh`. A set `$HOME` proves nothing.
- **Reading:** a missing or unreadable per-account file means defaults.
- **Writing machine-wide state when HOME is not usable:** fall back to the per-project location, say so once in the
  output (e.g. `slots: project scope — HOME not writable`), and never fail. With HOME usable, today's behaviour stays the default.
- **A scope the user chooses goes in the project's own config** (`.<plugin>.json`), never in HOME, so the choice
  is still there when HOME is not.
- **`${CLAUDE_PLUGIN_ROOT}` is fine to read** (shipped defaults); never write there.
- **Test it:** an affected suite runs one case with `HOME` pointed at a missing dir and one with a read-only HOME, in the container.
- Never detect Cowork or any other host by name. The rules above handle every such host without knowing which one it is.

**Beware `set -euo pipefail` when reading config.** `grep` exits non-zero when it matches
nothing, and with `pipefail` that status propagates out of `v="$(json_str …)"` and kills
the script. An absent key is normal. This shipped as a live bug in task-roadmap 1.0.1:
any `.task-roadmap.json` missing *any* key aborted generation, and it went unnoticed
because the one read that worked happened to sit inside an `&&` list where `set -e` is
suppressed. Helpers whose empty result is normal must end in `|| true` or `return 0`.

## Changing an Existing Plugin

When a plugin gains or loses a user-visible capability, four things drift apart unless
updated together. The marketplace entry is what people read before installing, and the
skill description is what decides whether the plugin ever activates — both are easy to
forget because neither is exercised by any test.

1. `<plugin>/.claude-plugin/plugin.json` — bump `version`, and refresh `keywords`. Touch
   `description` only if what the plugin *is for* has changed
2. `.claude-plugin/marketplace.json` — sync that plugin's `description` and `version`
   (identical text in both files)
3. `<plugin>/skills/<name>/SKILL.md` — add trigger phrases to `description:`, or the new
   capability is unreachable no matter how good it is. **At most 1200 characters, on one line:** the
   session's skill listing cuts a longer one (between 1257 and 1266 when measured), and the phrases after
   the cut never reach the model. So a new phrase replaces a weaker one: drop near-synonyms and command
   names the body covers, keep the plugin's owned vocabulary below, most distinctive first (PLUG-139)
4. The plugin's section in the root `README.md`, when the capability is worth a line there. It
   carries no versions, so a bump alone never touches it
5. The plugin README's `## Upgrading` section, when the release needs anything in a project that
   already uses the plugin: a capability moved or removed, a check that now fails on existing files, a
   renamed setting. Add `### <version>` with what to do and which check reports it; a release needing
   nothing gets no entry. A major release (X.0.0, X ≥ 2) always has one (PLUG-150)

**The plugin description is a pitch, not a changelog: 250 characters at most.** It says what
the plugin is for, in a sentence or two. The `/plugin` screen prints it in full, and when each
release added its feature to the text, five of seven grew to 800–2600 characters (PLUG-137). A new
capability goes to the README (step 4) and the trigger phrases (step 3), not here. Before a
release, run `bash scripts/check-descriptions.sh`: it fails on a description over the limit, on a skill
description over 1200 characters, on
any plugin whose `plugin.json` and `marketplace.json` disagree on description or version, on a README
with no `## Upgrading` section, and on a major release with no entry there (step 5).

**Check trigger phrases against the other plugins' skill descriptions.** Two plugins
competing for the same words is a coin flip at activation time. Today the vocabularies are
disjoint: docs-manager owns *docs / index / links / diagram / picture / CLAUDE.md / AGENTS.md /
external docs / catalogue / ingest / reference material / onboard / survey / legacy project / scattered docs /
doc too big / too many files in the docs folder / search the docs / find in the docs / confirm this doc / verified docs*,
remote-docs owns *Google Drive doc as reference / Drive folder / refresh the Drive docs / local copy of a Drive doc /
remote card / Claude artifact as reference / artifact card / folder purpose / what is this Drive folder for / team folder / company folder / scope of the folder / write to the Drive doc / update the shared sheet / convert to Google Docs / create a file on Drive / which file type on Drive / two sessions writing the same Drive file / share the cards with the team / cards on Drive / extract decisions / origin of a folder / folder cloned from git / folder copied by hand / search the Drive docs / is the Drive doc current / check the Drive for changes* (moved from docs-manager in PLUG-144; purpose PLUG-145), task-roadmap owns *roadmap / gantt /
timeline*, session-storage owns *storage / session data*, delay owns *delay / run later / run
tonight / run at night / wake* and says *job*, never *task*, crew owns *crew / coordinator / worker /
hand off / hold / hot spot / slot / stuck slot / land / copy / snapshot / inbox / mailbox / watchdog / progress report / adopt / import holds / end the crew / disband / working solo / crew active / crew task / team lead / worker lead / several teams* and says *slot*, never *job* or *queue* alone,
kickoff owns *kickoff / kick off / new project / start a project / bootstrap / questionnaire / charter /
quality level / quality gate / existing project / close the gaps / e2e viewer / test viewer / replay a test / watch a test run /
what to do next after kickoff / which tasks after kickoff*,
role owns *role / new role / specialist / start a session in a role / forgets its role after compact / role.md* (crew's coordinator and
worker, and a lead, are places in a team, never *a role* in a trigger phrase)
(docs-manager says *extract the external document*, remote-docs *extract decisions*; delay says *run the tests later*; kickoff says *which tests to have* and *seeing* a run, delay *timing* it; crew says *assign tasks to sessions*, task says *assignee* / *assign a task to a person* /
*my tasks*, PLUG-138).
No plugin puts a bare *init* in its trigger phrases: that is the built-in `/init`. An explicit
argument such as `/kickoff:kickoff init` is namespaced and fine (PLUG-070).
Bare *pdf / word / excel / docx /
xlsx* belong to Claude's built-in document skills — no plugin here claims them.

## Tasks

Task files live in `.tasks/` (`PLUG-NNN.md`), configured by `.task-config.json`.
**Both are local and untracked** (`.gitignore`): the user's working notes, not part of the public repo.
Never add them back to git. They stopped being tracked in PLUG-197; versions before that stay in the history.
So they exist only in this clone: the remote neither syncs nor backs them up.
The project workflow is `.tasks/_workflow/WORKFLOW.md` — it deliberately omits the
`bdd` step, since this repo has no Cucumber/Gherkin infrastructure; behavioural
coverage lives in each task's acceptance criteria and is implemented at the `tests`
step as plain bash test scripts.

**Tag names say what kind of label they are.** A task about a plugin is tagged
`<plugin>-plugin` (`task-plugin`, `crew-plugin`), never the bare plugin name: a bare
`task` reads as "this is a task". A cross-cutting capability is tagged `<name>-feature`
(`git-sync-feature`). Topic tags with no clash (`e2e`, `quality`) stay as they are.

## Working on a Specific Plugin

Refer to the plugin's own `CLAUDE.md` for architecture, conventions, and testing instructions.
