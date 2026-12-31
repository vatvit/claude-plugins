# role

Start a Claude Code session as a specialist of your project (art director, reviewer, DBA), and have it stay one.

Telling a session "you are now the reviewer" wears off: after compaction only a summary of it is left. And the rules
and experience of one specialist get in the way of another. With role:

- the role is in the **system prompt**, which compaction does not summarise;
- each role has a **memory of its own**, which other roles and ordinary sessions do not load;
- your roles are **plain files in your project**, and you decide which exist and what they say.

## Use

Ask Claude to *create a role for this project*. It asks a few questions and writes:

```
.roles/
  .gitignore         keeps the memories out of git
  start.sh           starts a session in a role
  art-director/
    role.md          who the role is, its zone, where its word is final, its rules
    memory/          its experience; Claude's built-in memory, pointed here
```

Then, in a terminal:

```
bash .roles/start.sh art-director
bash .roles/start.sh art-director --resume      # continue one; further arguments go to claude
```

A session has one role from start to end. For another role, start another session.

## What a session sees

| | In a role | Without |
|---|---|---|
| `CLAUDE.md`, `docs/` | yes | yes |
| The project's Claude memory | no | yes |
| The role and its memory | its own only | no |

So what every session must know belongs in `CLAUDE.md` or `docs/`. Other roles' files are not locked: they are
just not loaded.

## Good to know

- **Always resume with `start.sh`.** With plain `claude --resume` the role lasts only until the next compaction. The
  plugin notices and shows the right command.
- **An edited `role.md`** reaches a running session after its next compaction, or in a new session.
- **Memories are not in git**, because names and details slip into them. To share them, remove `*/memory/` from
  `.roles/.gitignore`.
- **`start.sh` refuses** `--settings`, `--agent` and the system prompt flags, which could displace the role or its memory.
- A rule in `role.md` is an instruction, not a lock: a role told not to edit code still can.
- `start.sh` works without the plugin; the plugin makes roles and watches for a lost one. In a project with no
  `.roles/` it does nothing.

It is runtime-free: bash, awk and, when the project uses it, git.

## Upgrading

What a project needs after you update to a release. A release not listed here needs nothing beyond updating and
running `/reload-plugins` in every open session. When `.roles/start.sh` is older than the plugin's, *which roles does
this project have* says so, and `role.sh update` replaces it.
