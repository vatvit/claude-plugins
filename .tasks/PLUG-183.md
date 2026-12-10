---
title: "remote docs in search: find searches local copies; remote-docs checks modified times in a batch, with a last-checked age"
status: proposed
priority: medium
tags: ["docs-manager-plugin", "remote-docs-plugin"]
created: 2026-12-10 12:00
---

# PLUG-183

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

**Why.** `docs.sh find` (PLUG-181) reaches remote documents only through their cards; a local copy
(`*.gdrive.local.md`, `*.artifact.local.md`) is skipped. And remote-docs knows a copy is behind only
offline: `LOCAL COPY STALE` compares the card's `remote-modified` with `copy-modified`. **Stale proves the
copy is behind; no stale proves nothing** — the provider may have changed since the card was last stamped.
Checking the provider's modified time is cheap (one metadata or listing call, no content); refreshing a
card is not (the whole document read, the card rewritten). So check often, refresh only what changed.

One task, decided by the user (2026-12-10), three parts:

1. **docs-manager `find` searches local copies.** A hit in a copy is shown under its card, marked as a copy
   with the version it was written from (its card's `copy-modified`), and as stale when the card's
   `remote-modified` differs. docs-manager reads those two fields as data (a shared contract, like
   `REMOTE_PROVIDERS`), never remote-docs code, and works without remote-docs installed.
2. **remote-docs: modified times by script, in a batch.** A script can never call the provider (only
   Claude talks to a provider, `remote.sh` header); it does everything around the one call:
   - prints the query per attachment: a Drive folder by its id with a recursive condition and a
     `modifiedTime >` filter on the oldest stamp among its cards, metadata only (no content snippets);
     the fallback when the server has no recursive query is the folder-by-folder walk of today;
   - takes the listing Claude saved and records the result for every card at once: `new` and `changed`
     as `diff` prints them, but no `gone` from a filtered listing (an absent file there is unchanged, not
     deleted — `gone` still needs the full listing);
   - full refresh uses the recursive query too, instead of one listing per sub-folder.
3. **Last-checked age, and a check forced when it is too old.**
   - When an attachment was last checked against the provider is recorded per project, **not in the
     card** (a check rewriting every card is git noise and team conflicts): `.git/remote-docs/`, or
     `<project>/.remote-docs/` outside git, never committed (root `CLAUDE.md`, per-project state).
   - `remote.sh due` lists the attachments whose last check is older than X, with their queries.
     X defaults to 1 h (the user, 2026-12-10), set in `.remote-docs.json`, optionally per attachment (a company folder changes
     rarely, a team folder often).
   - The skill: before searching or reading a remote source, run `due`; anything due gets the cheap check
     first; only files that changed are re-read. `find`'s copy marker stays offline and points there.

**Clarified with the user (2026-12-10): what goes in git and what does not.**
- `remote-modified` stays in the card, in git: it describes the card's content ("written from version T"),
  the same in every clone. Only `stamp` writes it, after the card was rewritten from that version.
- A check **never** writes the card. The version it saw at the provider and when it looked are one clone's
  observation: both go to the per-project state, next to each other. `remote.sh check` compares the seen
  version with `remote-modified` and reports `REMOTE CHANGED: <card> (provider T2, card T1)` — the card is
  behind, not only its copy. Part 2's "record the result for every card" means this state, never the card.
- No `.git`: the state is `<project>/.remote-docs/`. When git appears later, the state moves to
  `.git/remote-docs/` and the old folder is unused; a test covers both. A fresh clone has no state: every
  attachment is due, one cheap check each.

**X = 1 h (the user, 2026-12-10).** Affordable because only the cheap check is forced, and only when a
remote source is about to be used, not on a schedule. It needs:
- the state written atomically (temp file + `mv`), the later check winning: parallel sessions share it, and
  one session's check serves the others for the hour;
- no provider reachable (no connector, offline) never blocks: Claude answers from the card or copy, marked
  "not checked since <time>";
- a per-attachment X for folders that rarely change (a company folder: days).

## Acceptance criteria

- `find` reports hits in local copies under their card, with the copy's version; a stale copy is marked so;
  docs-manager suites pass without remote-docs present.
- A filtered listing never produces `gone`; a full listing still does.
- One query per attachment, built by the script from the cards; the listing format is today's
  `id<TAB>path<TAB>mimeType<TAB>modifiedTime`, rejected by line number when malformed.
- A check changes no committed file; a version seen newer than the card gives `REMOTE CHANGED`.
- `due` honours the default, the project setting and a per-attachment value; a check updates the
  last-checked record without touching any committed file.
- Works with HOME unset or read-only (state is per project). Host and docker; bash 3.2.
- Skill text: check before trusting a copy or card when a decision rests on it; a script never calls a
  provider. Both plugins' versions, READMEs, trigger phrases, marketplace; `check-descriptions.sh` ok.

## Current State

Proposed. Design discussed with the user 2026-12-10 (see Description). Next: `/task do`.
