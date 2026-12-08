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

**A receipt comes in any form**: a mail, a chat message, a word said aloud. The sender records it in its own
register, naming how it came. Two levels:
- *confirmed*: the receiver says it arrived;
- *confirmed and verified*: the receiver also named the version or the hashes, and they match. A mismatch is
  a *discrepancy*.

**Registers, one writer each.** Each team keeps a register of outgoing and a register of incoming.
- A row of the outgoing register *is* the package's manifest: its number, to whom, when, by which
  transport, the files with their versions and hashes. No separate manifest file.
- A register of a team's inputs from a client is a case of its incoming register, the client being the
  counterpart.
- A question is a row too: asked, in the outgoing register; answered, in the incoming one, naming the
  question's number. A shared question sheet for a client becomes a transport: an export of the register
  for that counterpart.

**`input` and `output` folders, nothing overwritten.** `output` holds copies of what went out, `input` what
came in, split by counterpart. When a new version or the same file arrives again, the old copy moves to
`archive/` with the date it was received and the start of its hash in the name, so names never clash. Work
goes on with the latest version only; whoever needs an old one finds it in the archive.

**An artifact is its source plus its name, not its file name.** `vision.md` from the client and
`vision.md` from another team are two artifacts. A new file from the same source under the same name is
offered as a new version; a person confirms.

**The layout is each team's.** How folders nest (per client, per client and project, per anything else) is
decided by each team for its own processes; the plugin sets only the rules above, never the nesting.

**A package sent and not confirmed is visible**: it waits, with its age.

## Proposed

These follow from the agreed points and the plugin's invariants (one writer per log, the log is the only
state, a definition is data). Each needs a yes, a change or a no.

1. **Declared in the definition.** Two new step kinds:
   - `kind: send` with `to: <role>` and `package: <name>`, and `needs:` the steps that make its files. It
     is done when a receipt is recorded (any form; verified if it names the hashes), not when the copy leaves. Before that it shows as *sent,
     waiting for receipt* in `next` and `waits`, with its age.
   - `kind: receive` with `from: <role>` and `package: <name>`. It is done when the package is in `input/`
     and its hashes are computed. Recording it writes the receipt for the sender.

   Today the same could be written as an action plus an approval `by:` the receiver. A kind of its own lets
   `lint` and `show` know a hand-over when they see one.
2. **The plugin writes and reads the registers.** It appends a row when a step sends or receives, reads
   the rows back, and a run's log names the row (`sent OUT-012`), which ties a step to its question.
3. **The receiver's inbox.** `process.sh inbox` lists the packages and messages addressed to the team's
   roles in its exchange folders and not yet received. A package that is received starts a run or feeds a
   `receive` step.
4. **A layout template per library**, filled from the run's inputs (e.g. `{client}/{project}/input/…`),
   so a team states its nesting once.
5. **A question is a message package.** Its receipt is implied by its answer. A separate receipt is
   required only when the answer will take a while: the step says so.
6. **Teams checked against each other.** When two libraries are configured, `lint` reports a `send` whose
   package no `receive` takes, a `receive` no `send` gives, and a `from:` role that no library declares.

## Open questions

- Hash algorithm: SHA-256 where the system has it (`sha256sum`, `shasum -a 256`), and what to do where it
  has neither.
- A version the sender reuses for different content: always a discrepancy, or a warning?
- Where the registers live (a markdown table in `output/` and `input/`, or a sheet) and their columns.
- A receipt that is never coming (the receiver dropped it): a way to withdraw a package.
