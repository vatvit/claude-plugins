---
title: "process-lifecycle: a hand-over protocol between teams — a package, its version, sending, a receipt, the sender's register of outgoing"
status: rejected
priority: high
tags: ["process-lifecycle-plugin"]
created: 2026-12-08 09:56
---

# PLUG-179

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | — | |
| 2 | requirements | — | |
| 3 | assessment | — | |
| 4 | poc | — | |
| 5 | domain-lens | — | |
| 6 | architecture | — | |
| 7 | tests | — | |
| 8 | subtasks | — | |
| 9 | implementation | — | |
| 10 | tech-debt | — | |
| 11 | reflection | — | |

## Description

Each person runs the process of their own team; runs of different teams are not linked, by design. What
links teams is what they hand each other. The user wants that exchange standard, predictable and flexible,
for any two teams, not one pair. Found while splitting a process between two teams in the sandbox (PLUG-178).

The protocol, as the user set it:
1. **Prepare.** The sending team prepares a package: something it wants to hand to another team. It lives
   with the sender.
2. **Send.** When it is ready, a copy goes to the receiving team. Both teams then hold it.
3. **Receipt.** The receiving team must confirm what it received.
4. **Record.** The sender records when and what was received.

A package is either **files** (transport: a Drive folder, mail, anything) or **a question / message**
(transport: an exchange file, a messenger, mail, anything). The plugin never carries it: the scripts never
touch the network; a person or Claude (each sending approved by the user) does.

Decisions agreed with the user (2026-12-08):
- **Every package is versioned.** By the team's own convention: a version in the file name, sometimes
  with a date-time. A sender outside the convention (another company, the client) or circumstances may
  not follow it, so the plugin always computes a content hash as well; a receipt names the version and
  the hashes, and a mismatch is a discrepancy, not a receipt.
- **Receipt is not acceptance.** A receipt says only "it arrived, and it is this". Judging the quality is
  a separate step of the receiver's (as team B manager's feedback in PLUG-178).
- **Each team keeps its own register of outgoing messages** (as a team keeps its own question log today).
  No register has two writers, matching the plugin's one-writer rule for a run's log.
- A package sent and not confirmed shows in `waits` with its age.

What exists and is reused: `request` + the exchange folder (an answer file validated as `record`),
`from:` / `by:` other people, `review:` file inputs that mark a change for the receiver (run.md, *Other
people*; format.md).

Open, to decide in the doc: how a definition declares a send and a receive (new kinds, or an action plus
an approval `by:` the receiver); the register's format and place; how the receiver sees what was sent to
it (an inbox); whether two teams' definitions are checked against each other by `lint`.

## Acceptance criteria

- The protocol is written in `docs/process/vision.md` (or a doc it links) and agreed with the user before
  any code: package, version and hash, send, receipt, discrepancy, the sender's register, transport.
- Then split into vertical slices, each with its tests (host, docker `bash:5`, `mutate.sh`), and its
  release steps per the root CLAUDE.md.
- Tried in the gitignored sandbox on the two-team split first.
- Nothing names the user's teams, clients or other projects (the repo is public): neutral names only.

## Depends on

- PLUG-178 (the two-team split it came from).

## Rejected (2026-12-14)

Rejected with the user. A process cannot be imposed on another team, and two teams' processes can differ
completely, so a hand-over that needs both teams to run process-lifecycle (Proposed 1, 3, 6) has no
consumer. The plugin itself was removed in PLUG-188. The one-sided core agreed here, and the "contract
between teams, tool from one team" framing, are kept in `docs/process/removed.md`.
