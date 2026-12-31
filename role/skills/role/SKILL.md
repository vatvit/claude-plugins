---
name: role
description: Use when a project needs Claude sessions that work as a specialist (art director, reviewer, DBA) and stay one after compaction, each with rules and a memory of its own apart from other roles. A role is a folder in .roles/, and a session is started in it from the terminal, for its whole life. Activate on "create a role for this project", "new role", "start a session in a role", "make Claude an art director here", "act as our reviewer in every session", "Claude forgets its role after compact", "keep a specialist's experience separate", "which roles does this project have", "change what this role does", "role.md", "start.sh for a role", a SessionStart line that starts with "role:", or /role:role. Not for crew's coordinator and worker, which are places in a team.
---

# role — sessions that work as a specialist

`<PLUGIN_ROOT>` is this plugin's directory, two levels above this file's folder.

```
bash <PLUGIN_ROOT>/scripts/role.sh new <name>    # the folder with a role.md skeleton
bash <PLUGIN_ROOT>/scripts/role.sh list          # roles, zones, start commands
bash <PLUGIN_ROOT>/scripts/role.sh update        # replace .roles/start.sh after a plugin update
```

## A role is given at launch

The user runs `bash .roles/start.sh <name>` in a terminal; add `--resume` to continue one. You cannot put the
running session into a role, or change its role: say so and give the command. If the user only needs a
specialist's look at one thing now, a skill or a subagent fits better than a role.

## Making a role

1. Ask what you cannot tell from the project, in one message: what the role looks after and when to come to it,
   where its word is final, its rules, what it must leave to others. Propose answers from the docs and the code.
2. Run `role.sh new <name>`: small letters, digits, dashes.
3. Fill `.roles/<name>/role.md` and show it to the user:
   - `zone`: one line, since other sessions choose by it. `decides`: one line; empty means it only advises.
   - Rules: short, only what differs from `CLAUDE.md`, which loads in a role too.
   - *Where my knowledge is*: links to the docs the role needs, not their content.
   - Keep *Where I write what I learn*, unless the project does it differently.
4. Give the user the start command. An edited `role.md` reaches a running session only after compaction.

A role does not see the project's own memory. If something there matters to every session, propose moving it to
`CLAUDE.md` or `docs/`.

## In a session started in a role

`CLAUDE_ROLE_NAME` holds its name. Your memory folder is the role's own. Write what you learn where your `role.md`
says; ordinary reflection is enough, there is no command for it. Leave other roles' memories alone.

## "role: This session was started in the role …"

If `CLAUDE_ROLE_NAME` is set (`echo "$CLAUDE_ROLE_NAME"`), the line is an old one from before a proper restart: ignore it.
Otherwise the session was resumed without `start.sh`. Tell the user at once and give them the command from that line: they quit
and run it. Continuing works for a while, but after compaction the role is gone and memory goes to the project's.
