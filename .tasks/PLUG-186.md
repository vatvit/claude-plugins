---
title: "docs-manager: links' anchor check slugs non-ASCII symbols unlike GitHub (→, ≥, ❌ headings reported broken)"
status: completed-progress
type: bugfix
priority: medium
tags: ["docs-manager-plugin"]
created: 2026-12-11 08:04
---

# PLUG-186: anchor slugs must match github-slugger for symbols

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | md_anchors slug(): ASCII DROP set + a 15-char non-ASCII list; anything else kept |
| 2 | requirements | skipped | the task's What |
| 3 | assessment | done | awk runs under LC_ALL=C: no Unicode classes, so classify by code point |
| 4 | poc | skipped | small |
| 5 | domain-lens | skipped | no new terms |
| 6 | architecture | done | decode each UTF-8 char to its code point; drop it when in a symbol/punctuation range table |
| 7 | tests | done | docs.test.sh A4s-a..h (red first): the three headings, Cyrillic, CJK, currency, a link keeping the symbol |
| 8 | subtasks | skipped | one change |
| 9 | implementation | done | docs-manager 2.2.2, 0b78eea |
| 10 | tech-debt | skipped | the range table covers the common blocks; a missed symbol is kept (lenient), noted as a limit |
| 11 | reflection | done | docs-manager CLAUDE.md md_anchors note; README Upgrading 2.2.2 |

## Why

`docs.sh links` (anchor targets, PLUG-140) reports BROKEN ANCHOR for links that GitHub resolves, when the heading
holds a non-ASCII symbol: `## Rain → the Wet State` publishes `rain--the-wet-state`, `## The core rule — Signal ≥
Threshold` publishes `the-core-rule--signal--threshold`, `### ❌ Reference only — the barred set` publishes
`-reference-only--the-barred-set` (leading hyphen — github-slugger does not trim). Seen in a consumer project with
10 such false reports, under both `C` and UTF-8 locales.

## What

- Slug by character class as github-slugger does: keep letters, numbers, marks, `_`, `-`, space; drop every other
  character (including em-dash, arrows, math symbols, emoji); spaces → `-`; no trim; `-N` de-duplication.
- Tests with the three headings above.

## Implementation

- `slug()` in `md_anchors` (`docs-manager/scripts/lib.sh`) walks the bytes. An ASCII char keeps the old rule. A multibyte
  char is decoded to its code point (`ord` from `AWK_FOLD`) and dropped when it falls in the range table in
  `BEGIN`: Latin-1 symbols, General Punctuation, arrows through dingbats (2190–2BFF), CJK and fullwidth
  punctuation, private use, emoji (1F000–1FAFF), tags and a few script-specific punctuation marks. It replaces the
  hand-written 15-char list, which the table covers. No trim, as in github-slugger.
- Limits: a symbol outside the table is kept, which is lenient and can only accept a link GitHub rejects. Whether
  Roman numerals (Nl) are kept is a guess.
- Verified: A4s on the host and in busybox, gawk and mawk. All suites green.

## Current State

Completed 2026-12-14 in 0b78eea.
