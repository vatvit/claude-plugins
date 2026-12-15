---
title: "docs-manager: docs.sh split — move headings out of an oversized doc into parts, re-pointing every anchor"
status: completed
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
| 1 | context | done | move.sh (PLUG-184) gave the link writer and lock; md_anchors the slug, without lines |
| 2 | requirements | done | per What; one heading per part; descriptions and folder card from the plan, never TODO |
| 3 | assessment | done | mechanics vs judgement as in the assessment note; md_anchors needs line numbers |
| 4 | poc | skipped | fixture-driven, then a real Cyrillic guide |
| 5 | domain-lens | skipped | no domain terms |
| 6 | architecture | done | split.sh; AWK_ATX shared with md_anchors; apply_link_map and project_lock shared with move |
| 7 | tests | done | split.test.sh 36 checks, seen red; 10 mutations red |
| 8 | subtasks | skipped | one release |
| 9 | implementation | done | docs-manager 2.4.0 |
| 10 | tech-debt | done | none new; test helpers copied per suite stay PLUG-182 |
| 11 | reflection | done | SKILL.md Splitting a doc, READMEs, plugin CLAUDE.md |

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

## Implementation (2026-12-15, docs-manager 2.4.0)

- `docs.sh split --outline <doc>` (line, level, subtree and own characters, heading path) and
  `docs.sh split <doc> --plan <tsv> [--folder-description <text>] [--dry-run] [--skip <path>]… [--also <dir>]…
  [--rewrite-mentions]`. Plan rows: `heading path<TAB>part<TAB>description`; a doc's one `#` title is left out of
  paths. Parts go to `<doc-dir>/<doc-name>/<part>.md`, heading as `#`, subtree shifted; a nested row is its own
  part with a pointer in its parent; the hub keeps the rest and a `PARTS` block where the first part was (a second
  split adds to it).
- New anchors: every output slugged by `md_anchors <file> n` (new: line numbers) and joined to the old ones through
  line provenance, so a de-dup suffix that changes in the hub is followed (`#example-1` → `#example`).
- Shared, not copied: `AWK_ATX` (the heading rule, now also md_anchors'), `apply_link_map` (the one link writer,
  extracted from `rewrite_links`), `project_lock`, the mention scanner and `in_skip` from move.sh.
- Different from the consumer tool's design: one heading per part (several headings into one part is not
  supported); the parts list is placed where the first moved heading was, not at each one.
- Tests: `split.test.sh`, 36 checks (O, D, S, T, R), seen red before the code (28 failing). Ten mutations each
  turned a case red. All docs-manager suites green: host, container, no HOME, git, gawk, mawk.
- Tried on a copy of this repo: the Ukrainian task guide split into two parts in 3.3 s; Cyrillic anchors in a test
  link re-pointed, image links re-relativised to `../images/`, `check` OK. That run found that `--dry-run` refused
  without a folder description; it now previews and says what is missing (D3).

## Current State

Completed in docs-manager 2.4.0.
