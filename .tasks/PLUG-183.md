---
title: "remote-docs: remote.sh find (local copies + provider queries, docs.sh find's format); modified times checked in a batch, with a last-checked age"
status: completed
priority: medium
tags: ["remote-docs-plugin", "docs-manager-plugin"]
created: 2026-12-10 12:00
---

# PLUG-183

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | remote.sh: status/check/diff/src_val; no state dir, no json config, no awk fold; see ## Architecture |
| 2 | requirements | done | Description + Acceptance criteria, agreed 2026-12-10 |
| 3 | assessment | done | ready; the provider part is untestable here (no MCP in tests): listings are fixtures |
| 4 | poc | skipped | engine proven in PLUG-181; Drive query syntax read from the connector's own tool description |
| 5 | domain-lens | done | check, seen version, due, local copy hit; see ## Architecture |
| 6 | architecture | done | see ## Architecture |
| 7 | tests | done | remote-docs find.test.sh D1–D5, C1–C6, F1–F7, H1 (red first); docs-manager F15 |
| 8 | subtasks | skipped | one slice, two plugins, disjoint files |
| 9 | implementation | done | 505c93d; see ## Implementation |
| 10 | tech-debt | done | diff_records shared by diff and checked; engine copy across plugins is the independence price, noted in both CLAUDE.md |
| 11 | reflection | done | see ## Reflection |

## Description

**Why.** `docs.sh find` (PLUG-181) reaches remote documents only through their cards; a local copy
(`*.gdrive.local.md`, `*.artifact.local.md`) is skipped. And remote-docs knows a copy is behind only
offline: `LOCAL COPY STALE` compares the card's `remote-modified` with `copy-modified`. **Stale proves the
copy is behind; no stale proves nothing** — the provider may have changed since the card was last stamped.
Checking the provider's modified time is cheap (one metadata or listing call, no content); refreshing a
card is not (the whole document read, the card rewritten). So check often, refresh only what changed.

One task, decided by the user (2026-12-10), three parts:

1. **Search of remote documents lives in remote-docs: `remote.sh find <term>… [--in <folder>]`** (the user,
   2026-12-10: remote logic belongs to remote-docs; a search of all docs runs both).
   - **Who searches what.** `docs.sh find` (docs-manager, unchanged): docs, `_index`, external and remote
     **cards**; it keeps skipping local copies. `remote.sh find`: **local copies** only, offline, each hit under
     its card, with the version the copy was written from (`copy-modified`), marked stale when the card is
     newer (`LOCAL COPY STALE`'s rule), and "not checked since <time>" from the last-checked state (part 3).
     Cards are never searched by both, so no hit is reported twice.
   - **Provider content.** For every attachment in scope it prints the query Claude runs: a Drive folder as
     `fullText contains '<word>'` combined with the folder's recursive condition, metadata only. Drive matches
     words, not regular expressions: a term `a|b` becomes `or` clauses; a term with other regex syntax is left
     out of the provider query, and the output says so. Claude makes the calls; the script never does.
   - **One output format, a shared contract (data, never code)**, like `REMOTE_PROVIDERS`: a doc line
     `<path> — <description>`, then `  <heading> (<first>–<last>) · <n> hits · <line>: <snippet>`, the same
     description/sections/cap/`nothing in …` shape and exit codes (0 found, 1 nothing, 2 usage). Each plugin
     implements it on its own; a test in **both** suites pins the format, so a drift goes red.
   - **The two meet in the skills, not in code** (precedent: "with kickoff installed, onboard first"). The
     docs-manager skill's *Finding things in the docs*: with remote-docs installed, run `remote.sh find` with the
     same terms too. The remote-docs skill: `due` first (part 3), then `remote.sh find`, then the provider
     queries it printed when the local answer is not enough. Without remote-docs, `docs.sh find` alone works
     as today.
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

## Architecture

Terms: a **check** is one cheap provider call for an attachment (metadata, no content); the **seen version**
is a file's modified time a check saw, when it differs from its card's `remote-modified`; an attachment is
**due** when its last check is older than its `check-every`.

- **Settings follow the plugin's model, not a new JSON file**: `check-every:` (`<n>m|h|d`, `0` = always) is a
  `.source.md` key, resolved per key by `src_val` like every other (a `.source.md` at the docs root is the
  project default); default `1h`; a bad value is `BAD SETTING`. This replaces the `.remote-docs.json` named in
  the Description: one place for settings, inherited down the tree.
- **State** (`state_dir`, `state_get`, `state_put` in `remote.sh`): `$(git rev-parse --git-common-dir)/remote-docs/`
  of the docs root's repo, or `<project>/.remote-docs/` (the root's parent folder) outside git. One file,
  `checks.tsv`: `checked<TAB>dir<TAB>epoch<TAB>utc` and `seen<TAB>card<TAB>time`, paths relative to the root.
  Written whole to a temp file in the same folder, then `mv`; a lost race costs one more check, never a
  wrong answer. Nothing from HOME.
- **`due [root]`**: `due<TAB>dir<TAB>last|never<TAB>how` per due attachment; `how` is the query for a Drive
  folder (`'<id>' in ancestors` or `parentId = '<id>'` when not recursive, no folders, `modifiedTime >` the
  oldest card stamp), `metadata: <n> cards` for files attached one by one, `list: artifacts`. Exit 0.
- **`checked <dir> <listing> [root]`**: runs `diff`'s comparison, drops `gone` (a filtered listing cannot
  show deletion), stores every `changed` record as a seen version (replacing the dir's earlier ones), records
  the check time, prints `new`/`changed`. `cmd_diff` is split into `diff_records` so both share one comparison.
- **`check`** adds `REMOTE CHANGED: <card>` (seen version ≠ `remote-modified`): the card is behind.
- **`find <term>… [--in <folder>]`** (`scripts/find.sh`, sourced): local copies only; the section engine and
  output format of docs-manager's `find`, carried as this plugin's own code (independence; the format is the
  contract, pinned by both suites). A copy's doc line adds `(copy as of <copy-modified>[; STALE: …][; due: …])`.
  Then `provider:` lines, one query per Drive folder attachment in scope: `a|b` → `or`, a term with other regex
  syntax left out and named. Exit 0 a copy hit, 1 none, 2 usage.
- docs-manager: only the skill line and a format test.

## Acceptance criteria

- `remote.sh find` reports hits in local copies under their card, with the copy's version, stale and
  not-checked marks; it never searches a card. `docs.sh find` is unchanged and its suite passes without
  remote-docs present.
- The output format is pinned by a test in both suites (docs-manager `find.test.sh`, remote-docs); the
  docs-manager skill says to run `remote.sh find` too when remote-docs is installed.
- Provider queries: one per attachment in scope; `a|b` → `or`; a term with other regex syntax is left out
  and named.
- A filtered listing never produces `gone`; a full listing still does.
- One query per attachment, built by the script from the cards; the listing format is today's
  `id<TAB>path<TAB>mimeType<TAB>modifiedTime`, rejected by line number when malformed.
- A check changes no committed file; a version seen newer than the card gives `REMOTE CHANGED`.
- `due` honours the default, the project setting and a per-attachment value; a check updates the
  last-checked record without touching any committed file.
- Works with HOME unset or read-only (state is per project). Host and docker; bash 3.2.
- Skill text: check before trusting a copy or card when a decision rests on it; a script never calls a
  provider. Both plugins' versions, READMEs, trigger phrases, marketplace; `check-descriptions.sh` ok.

## Implementation

- remote-docs 1.4.0: `due`, `checked` and check state in `remote.sh` (`state_dir`, `every_secs`, `due_state`,
  `check_how`, `diff_records` split out of `cmd_diff`); `changed` status row and `REMOTE CHANGED` in `check`;
  `check-every` validated as `BAD SETTING`; `provider_data` gains `query` and `listing`. `scripts/find.sh`:
  the section engine copied from docs-manager, `copy_marks`, `provider_term`, `provider_queries`.
- docs-manager 2.2.1: F15 pins the shared format; the skill points at `remote.sh find`.
- Two bugs caught by the suite: `allowed` returned 0 for a bad `check-every` (no explicit `return 1`, D4c),
  and one test expected "retry" to match "retries". Mutations seen red: the seen-version reset (C3), the
  section line format (F7c).
- Results: remote-docs find 39 (host, docker with git, gawk, mawk, no HOME, standalone copy) and remote 188 /
  182+4 skipped; docs-manager find 39; `check-descriptions.sh` ok.

## Reflection

- remote-docs `CLAUDE.md`: *Checks and search* (the invariants); how-to: *Checking for changes*, *Searching
  remote material*, the recursive query in *Refreshing*; SKILL commands, *With docs-manager*, triggers; READMEs.
- Root `CLAUDE.md`: remote-docs vocabulary gains *search the Drive docs / is the Drive doc current / check the
  Drive for changes*.
- No Upgrading entry: nothing fails on existing files until a check records a newer version.
- Settings went to `.source.md` (`check-every`), not the `.remote-docs.json` named in the Description: the
  plugin already has one inherited settings model.

## Current State

Completed. Not pushed.
