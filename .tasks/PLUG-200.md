---
title: "context-recall 2 — context-gather: less noise in the linked section (hub tasks, bold-heading markers, close boilerplate)"
status: approved
type: feature
epic: context-recall
priority: medium
tags: ["task-plugin"]
related: [PLUG-195]
created: 2026-12-15 14:01
---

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

Measured noise after 1.10.0 (consumer field report, 10 tasks): 25–40 % of linked rows on topic. Most frequent:
a plan task that mentions many tasks shows up in almost every extract via "mentions"; a bold-heading-only line
`**Name** (the user, date)` passes the empty-marker filter; a closing boilerplate line survives the template rule.

## Acceptance

- A task that mentions more than N tasks (a hub) is weighted as a sibling, not as a mention.
- A marker line whose only content is bold text and a date is no quote.
- Find why the boilerplate passed the 3+-tasks rule; fix the rule, not the phrase.
- Measured with context-recall 1 on both consumer registers: no case lost; on-topic share up.

## Progress (2026-12-15)

Done first, since measurement showed the docs section full of it on register 1: `_index.md` and `*.diagram.md`
are not read; fenced blocks (mermaid), link-list lines and frontmatter are skipped; table header and separator
rows are no rule. Measured: no case lost on either register; docs totals down 3–24 %. In task 1.11.0.

Still open from the acceptance: a hub task weighted as a sibling, a bold-heading-only marker line. Asked for by
register 1, low priority: a project-side exclude glob for docs that describe code. Measured since: with pointers,
the noise costs rows, not recall.

## Current State

Partly done (docs noise, in 1.11.0); hub and bold-heading items open.
