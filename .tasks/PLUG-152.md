---
title: "docs-manager: a PDF built from a markdown doc beside it is output, not an external doc"
status: completed
type: bug
priority: medium
tags: ["docs-manager-plugin"]
created: 2026-11-17 13:24
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 10 | Context | done | external.sh list_externals already skips a diagram render beside its source |
| 20 | Requirements | done | acceptance as written; plus: a PDF with a card stays reference material |
| 30 | Assessment | done | one line in list_externals; index and check both read it |
| 40 | POC | skipped | one-line rule |
| 50 | Domain | skipped | no domain terms |
| 60 | Architecture | done | not listed at all (like a diagram render); PDF only; a card wins |
| 70 | Tests | done | E3g-E3j in external.test.sh, seen red |
| 80 | Subtasks | skipped | small |
| 90 | Implementation | done | docs-manager 2.3.0, with PLUG-184 |
| 100 | Tech Debt | done | none |
| 110 | Reflection | done | README, plugin CLAUDE.md, Upgrading 2.3.0 |

## Problem

`docs.sh check` fails with `NO CARD` on `guide.pdf` when `guide.md` sits beside it and the PDF is
built from it. The index also lists it under *External documents* with "no card yet". docs-manager
already ignores a `.pdf` rendered from a diagram source beside it (README, *Recognised extensions*);
a PDF rendered from a markdown doc is the same kind of output. Writing a card for it would duplicate
the doc. Found in PLUG-151 (`docs/guides/uk/*.pdf`, built by `docs/guides/build.sh`).

## Acceptance Criteria

- `X.pdf` beside a markdown doc `X.md` is output: no `NO CARD`, not listed as an external document.
- The index may list it beside its doc (e.g. "PDF") or not at all: decide at architecture.
- A `.pdf` without a same-named `.md` beside it still needs a card.
- Test seen red before the fix; host and container suites green.

## Current State

Proposed. Until it ships, `docs.sh check` in this repo reports `NO CARD` for the PLUG-151 guide PDFs.

## Implementation (2026-12-15, docs-manager 2.3.0)

- `list_externals` (external.sh): `x.pdf` beside `x.md` is output, like a diagram render beside its source: not
  listed under *External documents*, no `NO CARD`. PDF only. **Unless it has a card**: found while writing the
  Upgrading note, a card someone already wrote would have dropped out of the index with nothing reporting it;
  a card says someone catalogued the file, so it stays reference material (E3j).
- Tests E3g–E3j in `external.test.sh`, seen red first. All suites green: host, container, no HOME, git, gawk, mawk.
- This repo: `index --write` dropped the two guide PDFs from `docs/guides/uk/_index.md`; `docs.sh check docs` is OK.

## Current State

Completed in docs-manager 2.3.0.
