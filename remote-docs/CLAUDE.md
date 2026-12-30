# CLAUDE.md — remote-docs plugin

Guidance for working on this plugin.

## What it is

Remote documents (Google Drive files and folders, Claude Artifacts) kept as **remote cards** under the
docs root: a runtime-free shell tool (`scripts/remote.sh`) plus a skill (`skills/remote-docs/`). Only
Claude talks to a provider, through its MCP or tool; no script makes a network call. Split out of
docs-manager in PLUG-144 (epic `remote-docs`, PLUG-143) with behaviour unchanged.

## Layout

```
remote-docs/
├── .claude-plugin/plugin.json
├── scripts/
│   ├── lib.sh             ← this plugin's helpers: docs walk, frontmatter (copied from docs-manager)
│   ├── remote.sh          ← the CLI: status / check / list / stamp / gone / copy-stamp / diff, purpose /
│   │                         purposes / questions, guard / repoint, pack / unpack, extracted, due / checked
│   ├── find.sh            ← `find`: local copies in docs-manager's find format; provider queries
│   └── test/{remote,find}.test.sh
├── skills/remote-docs/
│   ├── SKILL.md
│   └── references/how-to-remote-docs.md   ← card format, attach / refresh / copy / artifact procedures
├── README.md
└── CLAUDE.md
```

## The contract with docs-manager

The two plugins never source each other. They share **data**: the file names `<name>.<provider>.md`,
`<name>.<provider>.local.md` and `.source.md`, and the card fields `title`, `description`, `read-when`,
`relates-to`. docs-manager lists cards by those names and checks their links; this plugin owns
everything else. `REMOTE_PROVIDERS` exists in both, and each suite's CT1 pins the names: a new provider
changes both plugins.

`lib.sh` began as a copy of docs-manager's helpers (`docs_find`, `drop_git_ignored`, `AWK_FM_COMMENT`,
`fm_parse`, `fm_field`, `fm_list`, `fm_set`). That duplication is the price of independence (root
CLAUDE.md, *Plugin Independence*); a fix to one copy is checked against the other.

## Invariants (PLUG-112, epic `docs-gdrive`; artifacts PLUG-141; moved from docs-manager in PLUG-144)

A remote card (`<name>.<provider>.md`) describes a file kept with a provider — Google Drive (`gdrive`)
or a Claude Artifact (`artifact`) — with no local copy. Only the skill (Claude) talks to the provider;
the scripts stay offline.

- **One implementation, the provider as data.** `REMOTE_PROVIDERS` lists the names and `provider_data`
  holds everything that differs (the listing's container type, the URL key parameters). No other line
  may branch on a provider; a new provider is a name and, at most, a `provider_data` row.
- **`diff` has two modes, chosen by the attachment.** `.source.md` with `remote-id` mirrors a
  container: `new`/`changed`/`gone` in scope. Without it the cards were attached one by one (every
  artifact): only carded ids count, never `new`, because the listing holds everything the user can see.
  Only cards of `.source.md`'s `provider:` (default `gdrive`) are compared.
- **An access key never reaches a committed card.** `has_access_key` greps the whole card (a body link
  counts) for the provider's key parameters; outside a `publish: local` folder that is `keyed` /
  `REMOTE KEY`, and the key is never printed.

- **The name is the classifier.** `is_remote_card` matches `*.<provider>.md` for `REMOTE_PROVIDERS`;
  no script reads frontmatter to decide what a file is. docs-manager's index and orphan check rely on
  the same names (see *The contract with docs-manager* above).
- **The Drive id lives in the card** (`remote-id:`): a documented exception to "the file name is the
  link", since there is no local file. Do not add a `source:` key to local cards on its strength.
- **`stamp` is the only writer of `remote-modified:`** (besides `repoint`, which moves a card to a new file), as docs-manager's `external stamp` is of `digest:`, diff-guarded,
  shape-checked (RFC 3339, `Z` or a `±hh:mm` offset). The value comes from the provider through Claude.
- **`.source.md` is per-folder data, not config** (no plugin here takes a config file for it). It is a
  dot-file, so `docs_find` never lists it; scripts find it by path: `src_key` takes
  each key from the nearest one that sets it, from the card's folder up (PLUG-145).
- **`RD_KEEP_IGNORED=1` is the one opt-out of `drop_git_ignored`**, used by `list`,
  `diff` and the local-copy listing, so a local-only (git-ignored) attachment stays findable
  while no committed `_index.md` names it.
- **`diff` matches by Drive id, never by name or path** (PLUG-113). A rename or move is
  `changed` at most, never gone + new. Ids are compared as strings (`$1 ""`, RF7), and so are times:
  `…11Z` and `…11.986Z` do not order, so a time is only equal or not. Never compare them with `<`.
- **A script never deletes a gone card.** `gone` marks it (`remote-gone: yes`), `check` fails
  with `REMOTE GONE` until the user decides, and `stamp` clears the mark when the file is back.
  A marked card is not reported `gone` again; a marked card whose id is listed again is `changed`.
- **The listing is Claude's, written to a temp file from the MCP.** `diff` validates it (4
  fields, non-empty id) before anything else and prints nothing on a bad line. Scope (`recursive`,
  `include`, `exclude` in `.source.md`) is applied with `case` globs in `remote_in_scope`, the one place.
- **A local copy is `<name>.<provider>.local.md`, classified by name** (`is_remote_copy`), never a card and
  never a document (`list_docs` skips it). Its stamp is the card's `copy-modified`, written only by
  `copy-stamp`, which refuses unless the card's `.source.md` chain says `processed: local`: the agreement is
  checked by the script, not only by the skill (PLUG-115). Stale = `copy-modified` ≠ `remote-modified`,
  string inequality. Copies are listed with `RD_KEEP_IGNORED=1`, so a git-ignored copy is still checked.
- **No bytes through the MCP.** Copies are Drive's text rendering, written as text; a binary download is
  base64 that would be retyped with no checksum, so `content: sync` was rejected (PLUG-114).

## Plain-file origins (PLUG-167)

- **`ORIGIN_PROVIDERS` (`git copy`) are `.source.md` values, never card names.** `REMOTE_PROVIDERS` stays
  the one classifier of card file names, and the contract with docs-manager (CT1) is unchanged.
- `check` validates `provider:` against both lists; `questions` skips what only cards need for an origin;
  `diff` refuses an origin folder. No script fetches anything: git and copying are Claude's or the user's.

## Folder purpose (PLUG-145)

- **Settings live in `.source.md`, resolved per key** (`src_key`): the nearest `.source.md` from the folder
  up to the root that sets a key wins. A suggested purpose sets `writes`, `truth`, `cards` at its own
  level (`purpose_default`, the one table); an explicit key at that level overrides it. A custom purpose
  implies nothing. Do not go back to "nearest file wins as a whole" (`source_of`): a purpose-only
  sub-folder file would then hide its parent's `publish:` (PP1e).
- **The fallback is read-only**: `writes: never`, `truth: no`, `scope: project`, `cards: files`. Never make
  an undeclared folder writable by default.
- **`PURPOSE?` never fails `check`**; it is a note for attachments made before purposes existed.
  `PURPOSE INCOMPLETE`, `BAD SETTING` and `SCOPE UNKNOWN` do fail.
- **`.source.md` is a dot-file, so `docs_find` prunes it**: `source_dirs` walks folders and tests for it.
- **Pointer mode** (`cards: pointer`): `diff_pointer` compares the newest in-scope time with the pointer
  card's `remote-modified`. "Newest" is a string maximum, used only for equality, never to order cards.
  A deleted file does not change it; accepted, since a collaboration folder's files are temporary.

## Attachment questions (PLUG-146)

- **`questions` is the one list of what to ask**, and an answer is anything recorded in the `.source.md`
  chain (`src_key`), so a question is never asked twice. The how-to says "ask only what it prints"; do
  not add a question in prose without adding it here.
- **No git, no publish question** (`in_git`: the nearest existing folder in a work tree; git not
  installed counts as no repo). Nothing then writes a `.gitignore`.

## Writing (PLUG-147)

- **Scripts never write to a provider.** `guard` decides whether Claude may, and is the one place that
  does: READ-ONLY (exit 3) before STALE (exit 1) before PROPOSE/OK (exit 0). Keep that order: a read-only
  folder must refuse even when the card is current.
- **A scope wider than `project` proposes** even under `writes: free` (`wider_than_project`, by position
  in the scope order, so a custom scope placed after `project` counts as wider).
- **`repoint` is the only command that changes `remote-id`** on an existing card; it keeps the old one as
  `converted-from:` and never renames onto an existing file (RP3).
- **`guard` names the write's protection** once a write is allowed: `WRITE GUARD: revision | none | no
  in-place edit`, from `remote-type` in `write_guard`, the one place that maps a type to it (PLUG-155).
  READ-ONLY and STALE print no such line. A new file on Drive is a native Google file (a Google Doc for
  text), because only a Doc's writes are revision-guarded; the how-to's *Several sessions at once* holds
  the rules for parallel sessions.
- Slides are unguarded until tested; the how-to says so. Docs' real guard is `requiredRevisionId`, which
  only Claude can send.

## Cards on Drive (PLUG-148)

- **One Google Doc per attachment**, holding every `.source.md` and card under marker lines; scripts
  stay offline and work on an `unpack`ed temp folder. The Docs revision guard on the whole-body write is
  what keeps two sessions from overwriting each other; only Claude can send it.
- **`pack` is deterministic** (`.source.md` files, then cards, each in byte order; a missing final
  newline added), so `unpack` then `pack` is byte-identical (CD1f) and "nothing changed" is a string
  comparison. Local copies are never packed.
- **`unpack` validates every marker before writing anything** (`pack_path_ok`: relative, no `..`, a
  `.source.md` or a card) and only into an empty folder: the text comes from a shared document anyone
  with access can edit.

## Extracting decisions (PLUG-149)

- **`wants_extraction` is the one rule** for which cards are asked: every artifact, plus a card whose
  folder resolves to `truth: no` *from a declaration* (a suggested purpose's default counts) and whose
  purpose is not `reference`. An undeclared folder's fallback `truth: no` never counts: it is a safe
  default, not a statement that work happens there.
- **`extracted` is the only writer of `extracted-at:`**; `stamp` never touches it, so a newer version of
  the file makes `check` fail with `EXTRACT?` again (EX1e). It is an extra `status` row (`extract`),
  printed after the card's own, and never for an incomplete card.

## Cards kept current (PLUG-216)

- **The rule lives once, in the how-to's *Keeping cards current***; `SKILL.md` carries it in one sentence, and
  every other passage links to it. Its point is that Claude neither asks nor postpones: a wording such as "offer
  to refresh" or "say it is behind" anywhere brings the old behaviour back. `remote.test.sh` KC1-KC4 pin that.
- **No limit on `changed` cards** (reading is delegated instead); the "more than 20: ask first" limit is for
  *new* files, which no card misdescribes yet.

## Checks and search (PLUG-183)

- **A check never writes a card.** What a check saw is one clone's observation: per-project state
  (`state_dir`: the git common dir's `remote-docs/`, or `.remote-docs/` beside the docs root), `checks.tsv`,
  paths relative to the root, written whole via temp file + `mv`. `remote-modified` stays `stamp`'s alone.
- **`checked` drops `gone`**: the listing is usually filtered by `modifiedTime`, which cannot show deletion.
  `diff_records` is `diff`'s comparison, shared by both; do not grow a second one.
- **`check-every` is a `.source.md` key** (`every_secs`; `0` = always; default `CHECK_EVERY_DEFAULT`),
  resolved by `src_val`; there is no JSON config. `RD_NOW` (digits) stands in for the clock in tests.
- **What differs per provider is `provider_data`** (`query`, `listing`); the Drive query syntax is in
  `drive_scope` and `provider_term`, used only for a provider whose `query` is `drive`.
- **`find.sh` carries a copy of docs-manager's section engine** (`find_sections`, `AWK_FOLD`, `AWK_FENCE`,
  `AWK_CHARS`). The output format is the contract: both suites pin the same three patterns (here F7,
  docs-manager F15). A fix to the engine is checked against the other copy.

## Testing

```bash
bash scripts/test/run.sh   # every suite, under each awk this machine has (PLUG-211)
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q git gawk mawk && git config --global --add safe.directory "*" && bash scripts/test/run.sh'   # container: default, gawk, mawk, busybox awk
bash scripts/test/remote.test.sh                                             # host (git cases too)
bash scripts/test/find.test.sh                                               # host (checks and find; also in the container and with gawk/mawk)
docker run --rm -v "$PWD":/w -w /w bash:5 bash scripts/test/remote.test.sh   # container (git cases skipped)
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q git && git config --global --add safe.directory "*" && bash scripts/test/remote.test.sh'
docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'env -u HOME bash scripts/test/remote.test.sh'   # no HOME
```

Run host and container both: each catches what the other misses (root CLAUDE.md, *Shell Conventions*).
The plugin reads nothing from HOME. To prove independence, copy `remote-docs/` alone somewhere and run
the suite there.
