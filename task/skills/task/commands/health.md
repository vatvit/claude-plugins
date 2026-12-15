# /task health

`/task health <epic>` checks whether an epic's register still tells the truth: which open tasks look
stale, done, duplicated, or stuck waiting on the user or on another team. The dashboard (`/task do <epic>`)
answers "what next"; health answers "can I trust these statuses". `/task health` with no epic does the same
for the whole open backlog, `/task health tag=<t>` for the open tasks with that tag.

**When to run it, without being asked:** after a context reset, before answering "where are we" /
"what are we working on", and before planning the next work on an epic: the epic form. Before a backlog
review, "what is the situation", "what is open", or picking the next task when most tasks are in no epic: the
backlog form, since an epic's form never sees a loose task. A register that drifted gives a confident wrong
answer; this is the check that it did not.

```
<PLUGIN_ROOT>/scripts/epic-dashboard.sh <tasksDir> <prefix> <epic-ref> --mode health \
  [--stale-days N] [--user-marker "<phrase>"]... [--external '<ERE>']
<PLUGIN_ROOT>/scripts/epic-dashboard.sh <tasksDir> <prefix> --backlog [--tag <t>] \
  [--stale-days N] [--user-marker "<phrase>"]... [--external '<ERE>']
```

The epic form prints the dashboard's JSON plus a `health` object of **leads**, for open sub-tasks only. The
backlog form prints `{"scope":"backlog","tag":…,"open":N,"health":{…}}`: the same leads by the same rules, for
every open task but the epics themselves (their members are in it).

| Lead | Means |
|------|-------|
| `stale` | `in-progress`, its file unchanged for `stale_days` (default 7) or more |
| `waits_user` | the newest line with a wait-on-the-user phrase, with the days since the file changed |
| `waits_external` | a line with a wait word and another tracker's id (`ref`); our own prefix is never foreign |
| `maybe_done` | a commit naming the id is newer than the task file's last change |
| `maybe_duplicate` | two open tasks with near-identical titles |

Days come from git (the file's last commit; an uncommitted file counts as changed today), or from the
file's mtime outside git, where `maybe_done` is always empty. Pass the project's own phrases with
`--user-marker` (repeatable, replaces the defaults) and its tracker's id shape with `--external`.

## Judge every lead

A lead is a reason to look, never a verdict. Open the task (and, for `maybe_done`, the commit) and decide:

- done → propose `completed`; re-scoped or a retired goal → propose an appended note or `rejected`;
- a true duplicate → propose rejecting one, naming the other;
- a real wait → put it on the "waits on you" list with its exact question and its age.

Status changes follow the guardrail in `SKILL.md`: propose them, apply only what the user grants.
Never act on the lead alone.

## Where we stand

After the backlog form, the answer is a short list in the reply: the leads judged, what waits on the user,
what to take next. Nothing is written to a task. After the epic form, append a dated `## Where we stand (YYYY-MM-DD)` section to the epic, at most one per day (replace
today's if it exists): the goal and its value; per area, built / not built / next; waits on the user with
ages; waits on another team. It is the answer to "where are we" after the next context reset.
