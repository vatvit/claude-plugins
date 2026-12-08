---
title: Hand-over between teams — draft
description: Draft protocol for what one team hands another — a versioned package, sending it, a receipt, the sender's register of outgoing — independent of the transport. Agreed points and proposals awaiting agreement (PLUG-179).
---

# Hand-over between teams — draft

Status: **draft, not agreed.** *Agreed* is decided with the user; *Proposed* waits for agreement. No code
until the whole doc is agreed (task PLUG-179).

## Why

Each person runs the process of their own team, and runs of different teams are not linked: that is by
design. A process that spans several teams is whole because each team's definition says what it takes
from the others and what it gives them. What travels between them is the only link, so it must be
standard, predictable and flexible for any two teams. It came up when one process was split between two
teams in a sandbox (PLUG-178).

## Agreed

**The protocol.**
1. **Prepare.** The sending team prepares a *package*: what it wants to hand to another team. It lives
   with the sender.
2. **Send.** When it is ready, a copy goes to the receiving team. From then on both teams hold it.
3. **Receipt.** The receiving team must confirm *what* it received.
4. **Record.** The sender records when the receipt came and what it names.

**A package** is either *files* or *a message* (a question, a notice). Both follow the protocol.

**Transport is free.** Files may travel by a Drive folder, mail or anything else; a message by an exchange
file, a messenger, mail or anything else. The plugin never carries a package: the scripts never touch the
network. A person carries it, or Claude with a tool the session has, each sending approved by the user.

**Every package is versioned.** By the team's own convention, usually a version in the file name,
sometimes with a date-time. Someone outside the convention (another company, the client) or the
circumstances may not follow it, so the plugin also computes a **content hash of every file, always**. A
receipt names the version and the hashes; a receipt whose hashes differ from what was sent is a
**discrepancy**, not a receipt.

**Receipt is not acceptance.** A receipt says only "it arrived, and it is this". Judging its quality is a
separate step of the receiver's process, which blocks nothing on the sender's side.

**Each team keeps its own register of outgoing messages**, as a team keeps its own question log today.
No register has two writers.

**A package sent and not confirmed is visible**: it waits, with its age.

## Proposed

These follow from the agreed points and the plugin's invariants (one writer per log, the log is the only
state, a definition is data). Each needs a yes, a change or a no.

1. **Declared in the definition.** Two new step kinds:
   - `kind: send` with `to: <role>` and `package: <name>`, and `needs:` the steps that make its files. It
     is done when a matching receipt arrives, not when the copy leaves. Before that it shows as *sent,
     waiting for receipt* in `next` and `waits`, with its age.
   - `kind: receive` with `from: <role>` and `package: <name>`. It is done when the package arrives and its
     hashes are checked. Recording it writes the receipt for the sender.

   Today the same could be written as an action plus an approval `by:` the receiver. A kind of its own lets
   `lint` and `show` know a hand-over when they see one.
2. **A package manifest.** `send` writes `<package>.<version>.package.md` with the package id, the version
   as the sender names it, the sender, the receiver, the date, and one line per file: the path and its
   hash. A message package holds its text instead of files. The receipt is
   `<package>.<version>.<receiver>.receipt.md`, naming the same version and hashes. Each file has one
   author, as exchange answer files do today.
3. **The register is derived, not kept.** The register of outgoing messages is a report over the team's
   run logs: `process.sh outgoing` lists every package sent, to whom, its version, sent when, and
   *received* (when), *waiting* (how long) or *discrepancy*. It may also be written to a file for people,
   regenerated each time, never edited. That keeps the log the only state.
4. **The receiver's inbox.** `process.sh inbox` lists the packages and messages addressed to the team's
   roles in its exchange folders and not yet received. A package that is received starts a run or feeds a
   `receive` step.
5. **Where packages wait.** One exchange folder per pair of teams, or one shared folder, both work: the
   path names the receiver (`<exchange>/<to>/…`). Which is used is the project's configuration, not the
   definition.
6. **A question is a message package.** Its receipt is implied by its answer. A separate receipt is
   required only when the answer will take a while: the step says so.
7. **Teams checked against each other.** When two libraries are configured, `lint` reports a `send` whose
   package no `receive` takes, a `receive` no `send` gives, and a `from:` role that no library declares.

## Open questions

- Hash algorithm: SHA-256 where the system has it (`sha256sum`, `shasum -a 256`), and what to do where it
  has neither.
- A version the sender reuses for different content: always a discrepancy, or a warning?
- A receipt that is never coming (the receiver dropped it): a way to withdraw a package.
