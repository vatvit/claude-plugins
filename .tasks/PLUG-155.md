---
title: "remote-docs: safe parallel sessions on Drive; prefer a Google Doc over .docx/.md"
status: completed
priority: medium
tags: [remote-docs-plugin]
created: 2026-11-24 13:18
---

# PLUG-155: remote-docs: safe parallel sessions on Drive; prefer a Google Doc over .docx/.md

## Problem

Several Claude sessions can work on the same attached Drive folders. remote-docs protects only some writes:

- **Google Docs** are safe: `update_doc` with `requiredRevisionId` is rejected after another session's write. Cards on Drive (PLUG-148) use the same guard.
- **Google Sheets and Slides** have no guard. The same cell or slide is last write wins, silently.
- **Office files** (`.docx`, `.xlsx`) and **uploaded `.md`/text** files can't be edited in place at all.
- **Local cards** are files in a shared working tree. Two sessions that `stamp` or edit the same card are last write wins. `remote.sh` writes atomically but takes no lock.
- The rules are spread over *Writing to a remote file* and *Cards on Drive*, and nothing says what to do when **creating** a file on Drive. When Claude makes a new file there (for example in an `output` folder), it may upload a `.docx` or `.md`, which can't be edited safely later.

## Goal

- One place in the how-to says what is safe when several sessions work on the same attachment.
- `guard` tells Claude, for the file in hand, how a write is protected.
- When Claude creates a file on Drive, it prefers a native Google file (a Google Doc for text) over `.docx` or `.md`.

## Acceptance criteria

1. `remote.sh guard` keeps its exit codes and first line (READ-ONLY / STALE / PROPOSE / OK). When the write is allowed (exit 0), it adds one line chosen by the card's `remote-type`:
   - Google Doc → `WRITE GUARD: revision` (send `requiredRevisionId` from the read just done)
   - Google Sheet or Slides → `WRITE GUARD: none` (last write wins: append, keep off a tab another session edits)
   - anything else (Office, PDF, `.md`, unknown) → `WRITE GUARD: no in-place edit` (convert to Google format first)
2. The how-to gets a section **Several sessions at once**. For each file type it says what protects a write and what to do. It covers local cards: one session refreshes an attachment at a time, and crew holds are used when crew is installed. It is a pointer, not a dependency.
3. The how-to gets a rule **Creating a file on Drive**: a Google Doc for text (never upload `.docx` or `.md` unless the user asks for that format), a Google Sheet for tables, Google Slides for decks. The reasons: only Docs writes are revision-guarded, Office and `.md` uploads can't be edited in place, and a later conversion produces a new file with a new link.
4. Tests in `remote.test.sh` cover all three guard lines, plus no extra line on READ-ONLY or STALE. They pass on the host (bash 3.2) and in `bash:5`. At least one test is seen failing with the change reverted.
5. Release: version bump, marketplace sync, SKILL trigger phrases checked against the other plugins, a README line, and `check-descriptions.sh` green.

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | remote-docs CLAUDE.md, how-to *Writing* / *Cards on Drive*, `cmd_guard`; crew holds checked (none on these paths) |
| 2 | requirements | skipped | acceptance criteria above suffice |
| 3 | assessment | done | `remote-type` is already on every card; `guard` is the single pre-write point |
| 4 | poc | skipped | no unknowns |
| 5 | domain-lens | skipped | no domain model |
| 6 | architecture | done | one helper `write_guard <remote-type>` in remote.sh, called by `guard` after an allowed decision; exit codes unchanged |
| 7 | tests | done | WT1–WT8 in remote.test.sh; WT1–6 red before the code; mutation (document case broken) turned WT1 red |
| 8 | subtasks | skipped | one small slice |
| 9 | implementation | done | remote.sh `write_guard`; how-to: WRITE GUARD note, *Creating a file on Drive*, *Several sessions at once* |
| 10 | tech-debt | skipped | no shortcut taken; the Sheets/Slides gap is a provider limit, documented |
| 11 | reflection | done | remote-docs CLAUDE.md invariant; READMEs; SKILL triggers + root CLAUDE.md vocabulary; 1.2.0 |

## Result

- `remote.sh guard` prints a second line when a write is allowed: `WRITE GUARD: revision` (Google Doc),
  `none` (other Google types: Sheets, Slides), `no in-place edit` (Office, PDF, `.md`, unknown).
- How-to: *Creating a file on Drive* (native Google file, a Google Doc for text; no `.docx`/`.md` upload
  unless asked) and *Several sessions at once* (per-type table; local cards: one session refreshes an
  attachment at a time, crew hold when installed; never stamp from someone else's read).
- remote-docs 1.2.0 (plugin.json + marketplace). No Upgrading entry: nothing to do in existing projects.
- Tests: host 177/0, `bash:5` 172/0 (3 git cases skipped), `bash:5` + git 177/0, no HOME 172/0;
  `check-descriptions.sh` ok; suite green from a sibling-free copy.

## Current State

Completed. Not committed (waiting for the user's approval).
