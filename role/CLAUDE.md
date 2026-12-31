# role — design notes

Why it works this way, and what was checked on live sessions: [docs/role/design.md](../docs/role/design.md) in the
repo. This file holds what a change to the code must not break.

- **A role is given at launch only.** No command takes, switches or drops one in a running session (the user's
  decision): the earlier context would stay mixed in.
- **No machinery for lessons.** Claude's own memory, pointed at the role's folder, is the whole mechanism.
- **`templates/start.sh` stands alone.** It is copied into a project and run by the user without the plugin, so it
  sources nothing and keeps its own copies of the slug check and the JSON escape. The memory path is computed at each start; nothing
  machine-specific is written to a file.
- **Memory comes from the main tree in a worktree**, since it is untracked; `role.md` from the tree the script is in.
- **The state file is a contract with crew**: `<git common dir>/role/sessions/<session id>` (outside git
  `.role/sessions/`), lines `role= title= zone= decides= since=`. Change it only together with crew.
- **The hook is silent and forkless without `.roles/`**, and always exits 0.
- **`CLAUDE_ROLE_NAME` is inherited.** A `claude` started by hand from inside a role's session is recorded as that
  role though it does not have it. Known and accepted: it affects only what crew shows.
- HOME is never read, so nothing falls back when it is missing.

## Testing

```bash
bash role/scripts/test/run.sh                                  # host: bash 3.2 + BSD userland
docker build -t role-test role/scripts/test                    # once
docker run --rm -v "$PWD":/w -w /w role-test bash role/scripts/test/run.sh   # default, gawk, mawk, busybox awk
```

A fake `claude` on PATH records what `start.sh` passes, so no suite starts a session. What they cannot prove is
Claude Code's side: that memory follows `autoMemoryDirectory`, that the role survives compaction, and that the hook's warning
is shown. Check these by hand after a Claude Code upgrade that touches memory or the system prompt.
