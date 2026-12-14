---
title: "docs-manager: docs.sh split — move headings out of an oversized doc into parts, re-pointing every anchor"
status: approved
type: feature
priority: medium
tags: ["docs-manager-plugin"]
related: [PLUG-184]
created: 2026-12-11 08:04
---

# PLUG-187: docs-manager `docs.sh split`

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

## Why

`docs.sh advice` says to split a doc over the size / section bar, but the plugin cannot do it. A split by hand
breaks every `#anchor` into the moved sections — in other docs, in code comments, in task files — and the moved
text's own relative links. A consumer project wrote its own tool to act on the advice; this upstreams the idea.
Sibling of PLUG-184 (`docs.sh move`), which moves whole files; this moves headings.

## What (as the consumer's tool does it)

- The hub stays at the old path (frontmatter, intro, unmoved headings, a titles-only list of parts); moved
  headings go to `x/<part>.md` — so file links to `x.md` stay valid and only moved anchors change.
- A plan names headings by their path of heading texts (`"Scene > The Scene schema"`); a moved heading lands at
  `##` (or a given level) with its subtree shifted; a child may be carved out of a moved parent; new folders need
  a card (no `TODO` descriptions); `--outline <doc>` prints the tree with subtree / own sizes to plan from.
- New anchors are computed by slugging each output (de-dup suffixes included) and mapping by line provenance;
  every reference to a moved anchor is re-pointed, relative to the referrer or as a project-root path.
- `--dry-run`; `--skip <path>` for a peer's uncommitted file; never overwrites an existing part.

## Assessment note (2026-12-14)

What is mechanical, and so a script's job:
- an outline of the heading tree with sizes;
- cutting a heading's subtree into `x/<part>.md` and shifting its levels;
- computing the new anchors through `md_anchors`, the one slug, de-dup suffixes included;
- re-pointing every `file#anchor` reference through `doc_link_records`, which gives line and fragment;
- writing the parts list into the hub.

What is judgement, and so Claude's job, given to the script as a plan:
- which headings move, and what the parts are called;
- the hub's intro text;
- each new folder card's description.
That split is already the task's design (`--outline` to plan, a plan file to execute, `--dry-run`).

It depends on PLUG-184's shared move and link-rewrite helper. Re-check at the start of the work.
