---
title: role plugin — design
description: Agreed design of the role plugin: a session is started in a role, with the role in its system prompt and a memory of its own, and what crew reads from it.
---

# role plugin — design

**Status: agreed with the user on 2026-12-31. Built: the plugin (`role/`, 0.1.0, PLUG-220) and
crew's part (crew 2.11.0, PLUG-221). Epic: PLUG-219.**

## Goal

A Claude session is started as a specialist (art director, reviewer, DBA), stays one after compaction, and works in
that role only, with nothing of another role mixed in. The plugin knows how to start a role; the project says which
roles exist.

## Decided with the user

- **A role is given at launch, for the whole session.** No taking, switching or dropping a role in a running
  session: its earlier context would stay mixed in. For a passing need there are skills.
- **No mechanism of its own for lessons.** Experience comes from ordinary work and reflection, as in any session.
  A role only keeps it in its own files, apart from other roles.
- **Nobody lists what to insert.** Claude, in a role or not, knows where its knowledge and experience are, and
  reads them when needed.

- **`CLAUDE.md` loads in a role as usual.** Its rules hold for every session of the project.
- **A role's memory is not in git.** Names and details slip into it easily. `role.md` is in git.
- **Project knowledge goes to `docs/`**, whoever learned it; a role's memory is not a second knowledge base.

## A role is a folder

```
.roles/
  .gitignore         */memory/
  start.sh           starts a session in a role
  art-director/
    role.md          who I am, my rules, where my knowledge is
    memory/          this role's own Claude memory (MEMORY.md and its files)
```

`role.md` frontmatter: `title`; `zone`, one line on what the role looks after and when to come to it; `decides`,
where its word is final (elsewhere it advises). The body holds the rules and links to the knowledge the role needs,
in its folder or in `docs/`.

## Start

`bash .roles/start.sh art-director` runs `claude` with:

| Part | How | Effect |
|---|---|---|
| Role | `--append-system-prompt-file <role.md>` | added to the default system prompt, which compaction does not summarise |
| Experience | `--settings` with `autoMemoryDirectory` = the role's `memory/` | Claude's built-in memory reads and writes there instead of the project's |
| Name | `--name`, `CLAUDE_ROLE_NAME` | the session is recognisable to the user and to the hook |

`--settings` and the system prompt flags are refused, as they could displace the role or its memory. Started in a
worktree, it still uses the main tree's `memory/`. Other arguments go to `claude` as they are, so `start.sh art-director --resume` continues a session with its role.
The memory path must be absolute, so the script works it out at each start and nothing machine-specific is
committed. The script lives in the project because a plugin cannot put a command on the user's PATH.

`claude --agent` is not used: it replaces the whole default system prompt.

## What a session sees

| | In a role | Without |
|---|---|---|
| `CLAUDE.md`, `docs/` | yes | yes |
| Project memory | no | yes |
| Own role and its memory | yes | no |
| Another role's memory | no | no |

So what every session must know belongs in `CLAUDE.md` or `docs/`, not in the project memory.

## Where a role writes what it learns

| What | Where | Example (art director) |
|---|---|---|
| Knowledge about the project, decisions, the user's taste in this product | `docs/` | "light backgrounds, no gradients" |
| The user's preference for every session | `CLAUDE.md` | "answer briefly" |
| The user's preference for how this role works | `role.md` | "show three variants before drawing the final one" |
| The role's own working experience | its `memory/` | "the export loses thin lines; check at 100%" |

A preference about one role is project-specific, because the role is. So it stays in the project, in `role.md`,
never in the user's personal `CLAUDE.md`. The user is told of a change to `role.md`, as it changes the role.
The new-role template carries this table's rule in its text, and a project may edit it.

## The one hook

`SessionStart`, silent in a session that never had a role:

- With `CLAUDE_ROLE_NAME` it writes the session file for crew.
- With a session file but no `CLAUDE_ROLE_NAME`, the session was resumed without the script. It says so and prints the
  command to resume properly, so the role is not lost unnoticed.

No reminder on each message: the role is in the system prompt.

## With crew

Two axes: crew says the place in the team (coordinator, worker), role the speciality. Crew rules win on
coordination and git. Neither plugin needs the other. The contract is data, never code: crew reads
`$(git rev-parse --git-common-dir)/role/sessions/<session id>`, `key=value` lines, by the session id it already keeps.
That id is unchanged by `/compact` (seen in 82 compactions of 4 sessions).

| Key | Value |
|---|---|
| `role` | role name |
| `title`, `zone`, `decides` | from `role.md`, refreshed at every `SessionStart` |
| `since` | epoch |

Crew shows the role in `status` and in the sender line of a message. The coordinator sees `zone` and `decides`,
never the full rules of other roles. The role declares `zone` and `decides`; what follows from them (who is asked, who gets a
task, how a dispute ends) is crew's: [teams.md](../../crew/skills/crew/references/teams.md). Who leads whom never comes from a role
either way. In crew's own texts coordinator/worker is a *position*.

## Not in the first version

Role inheritance, personal roles of the user, shipped templates, hard bans by a `PreToolUse` hook. Until then a
role's "do not" is an instruction, not a guarantee.

## Checked on live sessions

Claude Code 2.1.358, 2026-12-31, `claude -p` with Haiku (PLUG-220). Not checked: an interactive terminal session.

| Case | Result |
|---|---|
| Two roles and a session without one | each knows only its own role and memory |
| Asked to remember something | written to the role's `memory/`, nothing to the project's |
| `/compact`, started with the script | role and memory still there; same session id |
| Resume without the script, before compaction | role still there and memory still written to its folder, but in one run what was in it was no longer known |
| Resume without the script, then `/compact` | **role gone from the system prompt**, left only in the summary; **memory path back to the project's** |
| `role.md` edited in a running session | old text until compaction, then the new one; a fork had the new one at once |
| `/clear` | new session id; role, memory and `CLAUDE_ROLE_NAME` stay |
| Fork | new session id; the hook sees `CLAUDE_ROLE_NAME` |

The built plugin was then run the same way, with Claude Code's default permissions: writing to the role's memory asked for
no permission, role and memory survived `/compact`, and a plain resume showed the hook's warning.

So the hook's warning about a resume without the script guards a real loss. The separation is of context, not of
access: a session can still open another role's files if it goes looking.
