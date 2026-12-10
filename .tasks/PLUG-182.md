---
title: "docs-manager: one helper file for the test suites instead of a copy of check/has/fresh/doc in each"
status: proposed
priority: low
tags: ["docs-manager-plugin", "quality"]
created: 2026-12-10 09:35
---

# PLUG-182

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

Each suite under `docs-manager/scripts/test/` defines its own `check`, `has`, `fresh` and a `doc` fixture
writer; PLUG-180 added `advice.test.sh` as one more copy, following the pattern rather than fixing it there.
The copies already differ slightly (the pass/fail counters, `doc`'s arguments, how `skipped` is reported).

Move them into one sourced `scripts/test/lib.sh` (inside the plugin, so it still copies out alone), keep each
suite's output format, and drop the copies. Within one plugin this is the duplication the root CLAUDE.md
asks to remove.

## Acceptance criteria

- One definition each of `check`, `has`, `fresh` and the fixture writers, sourced by every suite.
- Every suite's pass count unchanged on host and in docker, and the standalone copy of the plugin passes.
- A defect put into the shared `check` fails every suite (seen failing).
