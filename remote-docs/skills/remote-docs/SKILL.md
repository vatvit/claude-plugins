---
name: remote-docs
description: Use when documents that stay with a provider (Google Drive files and folders, Claude Artifacts) are kept in the project's docs as remote cards, read through the provider's tool, never copied in. Activate on "attach this Google Drive doc to the docs", "remote card", "attach a Drive folder", "refresh the Drive docs", "is the Drive doc current", "check the Drive for changes", "search the Drive docs", "keep a local copy of the Drive doc". Before changing a file in an attached Drive folder: "write to the Drive doc", "update the shared sheet", "convert the docx to Google Docs", "create a file on Drive", "which file type on Drive", "two sessions writing the same Drive file", STALE, READ-ONLY, WRITE GUARD. Claude Artifacts as reference: "attach this artifact link to the docs", "artifact card", REMOTE KEY, REMOTE GONE (not for publishing one). A folder's purpose and origin: "what is this Drive folder for", "folder purpose", "team folder", "company folder", "scope of the folder", "origin of a folder", "folder cloned from git", "folder copied by hand", PURPOSE?. Cards on Drive: "share the cards with the team", "cards on Drive". Decisions in working material: "extract decisions", EXTRACT?.
version: 1.0.0
---

# Remote Docs

A **remote card** (`<name>.gdrive.md`, `<name>.artifact.md`) sits under the docs root and says what a
remote file holds, when to open it and where inside it to look; Claude opens the provider only when the
card says the answer is there. `scripts/remote.sh` keeps the cards honest offline: it never calls a
provider.

**Read [`references/how-to-remote-docs.md`](references/how-to-remote-docs.md) in full before attaching,
refreshing, copying or answering from a remote document**, and work from that file. This file deliberately
states neither the card format nor the procedures.

**A card always matches its file.** Update it right after changing the file, and as soon as you notice a
mismatch, whatever the task is, without asking (the how-to's *Keeping cards current*).

## Commands

```bash
bash <PLUGIN_ROOT>/scripts/remote.sh check [root]    # what needs attention (default root: docs)
bash <PLUGIN_ROOT>/scripts/remote.sh list  [root]    # every remote card, git-ignored ones too
bash <PLUGIN_ROOT>/scripts/remote.sh purposes [root] # what each attached folder is for: run before working in one
bash <PLUGIN_ROOT>/scripts/remote.sh due [root]      # attachments not checked against the provider lately: run before using them
bash <PLUGIN_ROOT>/scripts/remote.sh find <term>… [--in <folder>]   # search the local copies; prints the provider queries
```

The rest (`status`, `stamp`, `gone`, `copy-stamp`, `diff`, `checked`, `purpose`) are in the how-to, with the step that uses each.

`<PLUGIN_ROOT>` is this plugin's directory — resolve it relative to this skill file.

## With docs-manager

When the docs-manager plugin is installed, its `_index.md` lists remote cards and its link check
covers them; its `check` only counts them and leaves their validation to `remote.sh check`. Run both.
Its `docs.sh find` searches the cards; `remote.sh find` searches the local copies in the same format.
Searching all docs runs both with the same terms.
