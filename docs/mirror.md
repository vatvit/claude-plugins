---
title: Publishing a mirror
description: How this repo is exported, as snapshots, into a mirror repo published under another identity: what is copied, how names are replaced, the leak gate, drift.
---

# Publishing a mirror

This repo is the source of truth. A **mirror** is another git repo holding the same plugins under another
identity (marketplace name, owner, author URL). History never crosses: the mirror receives **snapshots**, one
commit per sync, written by `scripts/mirror-export.sh`. Decided in PLUG-196.

```
bash scripts/mirror-export.sh export <mirror-dir>   # one snapshot commit in the mirror, or "up to date"
bash scripts/mirror-export.sh status <mirror-dir>   # how many source commits the mirror is behind
```

The user runs it; nothing triggers it. It never pushes the mirror: that is a separate step, behind the mirror's
own pre-push hook (`scripts/check-push-leaks.sh install`, run in the mirror).

## Neither side names the other

| Where | File | Holds |
|---|---|---|
| this repo | `scripts/mirror.conf` | `id.<key>=<value>`: this repo's own names; `exclude=` paths never exported |
| the mirror | `.mirror/conf` | `id.<key>=<value>`: the mirror's value for every key above; optional `exclude=` lines |
| the mirror | `.mirror/marketplace-overlay.json` | optional: the mirror's own plugin entries, merged into `marketplace.json` |
| the mirror | `.mirror/manifest`, `.mirror/upstream` | written by the export: the files it owns, the source commit it took |

The mirror's path is an argument, never stored here. This repo never names a mirror.

## What one export does

1. **Refuses** when the mirror has uncommitted changes, when `.mirror/conf` lacks a key of `scripts/mirror.conf`,
   when a file the last export wrote was changed in the mirror since (the fix belongs in the source), or when a new
   source file would overwrite a file only the mirror has.
2. **Takes the committed tree** (`git archive HEAD`, so uncommitted work never leaks), drops the `exclude=` paths
   of both sides, and replaces every `id.` value with the mirror's, longest first, only where it stands as a whole
   word (`Vat` is replaced, `private` is not). Binary files are copied as they are.
3. **Writes** the owned files, deletes the owned files the source no longer has, and never touches a file only the
   mirror has. `marketplace.json` gets the overlay's entries appended to its `plugins` list.
4. **Regenerates the doc indexes** with the exported docs-manager, since the mirror's own docs folder and the
   excluded `docs/guides/` change what `docs/_index.md` lists. The generated `AUTO-INDEX` block of an owned
   `_index.md` is the export's output, not a mirror edit: the edit check skips it.
5. **Gates on leaks.** Every source `id.` value, and the mirror's own deny list (`.git/push-deny`) when it has one,
   is matched against the staged change and the commit message by `check-push-leaks.sh staged`, the matcher the
   pre-push hook uses. A hit prints file and line and puts the mirror back as it was: no commit.
6. **Commits** with the mirror's own git identity: subject, the subjects of the source commits since the last sync
   (names replaced), and the trailer `Upstream: <old>..<new>`. Source commits and authors are never copied.

A source commit that touches only excluded paths changes nothing in the mirror, so it is not counted as drift and
an export after it is a no-op.

## Limits

- The leak gate reads text. A token inside a binary file (an image) is not found.
- A link from an exported doc to an excluded path breaks in the mirror; `docs.sh links` there says so for `docs/`.
  The root README therefore links neither `CLAUDE.md` nor `docs/guides/`.
- The overlay is appended as text: it must hold whole plugin objects, comma-separated, in the format of
  `marketplace.json`.
