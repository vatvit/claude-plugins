# Slots: one queue for machine time

The coordinator owns CPU and browser time. Sessions ask for a slot with an estimate and start
nothing heavy without one. Extra load makes e2e tests time out, and then nobody can tell a real
failure from load.

| Class | Runs with | Use for |
|-------|-----------|---------|
| `cpu` | other `cpu` slots | unit runs, builds, bakes, renders: untimed work |
| `exclusive` | nothing | a browser/e2e run, anything load-sensitive |
| `quiet` | nothing, and pushes and background jobs wait | timing measurements |

**Scope.** The queue is shared by the machine by default. `config set slotScope project` keeps it in the
repo instead (only this repo's crew queues together); that is also where it goes, with one notice per
crew, when HOME is not writable (a sandbox, Cowork), which needs no setup. **Either way the queue then
covers only this repo:** crews in other repos on the machine do not wait for its slots, nor it for theirs,
so an `exclusive` slot no longer keeps their runs off the machine. Machine scope needs a usable HOME.

**One queue for the machine.** CPU, memory and Docker belong to the Mac, not to a repo, so every
crew on it shares the queue (`~/.claude/crew/slots`). An `exclusive` run in one repo makes a run in
another repo wait. `slot list` and `status` show every slot, another crew's tagged `[crew]`. Each crew
still decides only over its own: `release` takes only this crew's slots, and a `quiet` slot holds only
this crew's pushes. A slot whose owner is gone (left, ended, replaced) is dropped by the next slot
command. Only crew members queue; working alone, see [solo.md](solo.md).

**Order:** first anything failing on the shared branch (`--prio failing`), then the user's
critical asks (`--prio critical`), then the shortest first, then first come. No slot passes a waiting
`exclusive` or `quiet` slot that was requested before it, short or not, unless its priority is higher.
Shortest-first alone let short `cpu` slots, each allowed beside the running ones, keep a long
`exclusive` waiting for over an hour (PLUG-096), and later, shorter `exclusive` slots pushed a 50-minute
review run back by hours (PLUG-101).

**One plan for everyone (PLUG-102).** Every crew and every Claude account on the machine computes the
same order from the queue alone. The memory budget is the largest `slotMemGB` any queued slot was
requested under, never the viewer's own. Two accounts with different budgets once each saw the other's
slot first, and neither started for nine hours.

**A stuck slot is passed.** A waiting slot that can start now but does not shows as `STUCK` and holds
nobody back. Its owner can still start it. Two things make it stuck:
- `its waiter sees: behind #N`: its `slot run` waiter checked after the last slot event and still saw
  something ahead. Each waiter leaves that reason in `~/.claude/crew/slots.wait` on every poll.
- `no start for Nm`: no slot started, ended or was requested on the machine for `slotStuckMin` (10)
  minutes. This catches a waiter from an older crew, or a `slot request` nobody started.

`watch` reports every stuck slot, whichever crew it belongs to.

**Ignoring another crew (PLUG-104).** `config set slotIgnoreCrews <crew-id>…` (project layer) lets
this crew stop waiting for a crew whose work is known to be light. Its slots still show in `slot list`,
marked `ignored`, but hold back none of ours, running or waiting. The other crew still waits for ours.
Set it only on the user's word, like `committer` and `push`: it trades the other crew's protection
from load for ours.

**A member's wait reaches the coordinator (PLUG-107).** When a member's slot starts after waiting
longer than `slotWaitMin` (20), or a `slot run` goes past its estimate, the coordinator gets a mail
(`SLOT — #N started after 40m waiting`, `#N is past its 20m estimate, still running`). The
coordinator's own slots mail nobody.

**Memory and groups (PLUG-090).** The limit is often memory, not CPU: one build may use one core and
10 GB, so two of them side by side get OOM-killed (exit 137), but making them `exclusive` idles the
other cores. Two options on `request` and `run` say what actually conflicts:

- `--mem <GB>` declares a `cpu` slot's memory. With a budget (`slotMemGB`, set per account with
  `config set --user slotMemGB 14`: it describes the machine), `cpu` slots that declare memory start
  while their sum fits. A slot larger than the budget runs alone. Without a budget, `--mem` is only
  shown. A slot that declares nothing always fits.
- `--group <name>` puts the slot in a named group: at most one slot of a group runs at a time, and
  anything outside the group runs beside it. For example, `slot run cpu 30 --mem 10 --group heavy-build -- ./build.sh`.
  **A group is a kind of conflict, not a kind of job.** When two different jobs must never run together (a full
  test suite and a GPU job give false failures side by side), give both one group named for what they fight
  over, e.g. `--group gpu-or-suite`, never `--group suite` and `--group gpu`: two groups never wait for each
  other. Say which job it is in `--why`, which `slot list` shows (PLUG-156).

A slot never passes a waiting slot it competes with that was requested before it: a `cpu` slot an
`exclusive` or `quiet` one, a slot with memory another with memory, a group member another of its
group. `slot list` shows each slot's memory and group, and the budget in use.

| Command | Use |
|---------|-----|
| `slot run <class> <min> [--mem GB] [--group G] [--prio P] [--why T] -- <cmd…>` | **the default.** It requests, waits, runs, and releases even on failure. It returns the command's exit code. The command gets `CREW_SLOT_ID`, `CREW_SLOT_CLASS`, `CREW_SLOT_MEM` and `CREW_SLOT_GROUP`, so a lock or log it writes can name its slot |
| `slot request <class> <min> …` then `slot start` / `slot done` | when the run is not one command |
| `slot list` | the queue with each slot's ETA. A slot running longer than its estimate plus `slotGraceMin` shows as **STALE** |
| `slot cancel [id]` | leave the queue |
| `slot clear` | exits 0 when no quiet slot is running. Put it in front of pushes, retries and watchers: `slot clear && git push` |
| `slot release <id>` | coordinator only: remove a stale slot of this crew |
| `msg queue-moved "<why>"` | the coordinator tells every waiting session its new time and why |

- `slot run` blocks until the slot opens. If the wait may be long, start it with the Bash tool's
  `run_in_background`, so the session is not stuck inside a tool call.
- `done` / `release` print who can start now. Then send `msg queue-moved`, because sessions
  that wait without being told assume they have been forgotten.
- Wrap the project's heavy commands once, for example `slot run exclusive 15 -- ./e2e.sh`, so
  nobody has to remember to.

## Docker in a copy (PLUG-068)

A copy is its own folder, so compose names it its own project (`<repo>-<name>`): its containers,
networks and volumes do not meet the main tree's. What still collides is what the project fixes by
hand, and `copy new` prints it once, read-only, from `docker compose config`: a `name:`,
`container_name`, a fixed tag on a built image, host ports, mounts outside the project, external
volumes. crew never changes the compose files; if the report lists anything, run Docker from the
main tree only, or make those values differ per copy yourself.

- A compose run in a copy with **no host ports** takes a `cpu` slot; one that **publishes host
  ports** takes `exclusive`, since a second copy cannot bind the same port.
- A one-off unnamed container is isolated already and needs no compose: `docker run --rm -v
  "$PWD":/w -w /w <image> <cmd>`, with no `--name` and no `-p`. Its traps: the mount (mount the
  copy, not the main tree), a fixed image tag you build to, and a named volume (`-v name:/path`),
  which every copy shares. It still takes a `cpu` slot like any heavy run.
