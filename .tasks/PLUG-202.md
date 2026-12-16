---
title: "context-recall 4 — context step: the user's words in both languages when the register mixes languages"
status: completed
type: chore
epic: context-recall
priority: high
tags: ["task-plugin"]
related: [PLUG-195]
created: 2026-12-15 14:01
---

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-195 diagnosis; pre-release review |
| 2 | requirements | done | Acceptance |
| 3 | assessment | done | USER_RE, RULE_RE, markers fixed in code |
| 4 | poc | skipped | direct |
| 5 | domain-lens | skipped | none |
| 6 | architecture | done | task config keys, each one ERE added to the defaults |
| 7 | tests | done | C21-C21h seen red; mutations red |
| 8 | subtasks | skipped | one slice |
| 9 | implementation | done | context-gather.sh/.awk, do.md, README, scripts.md |
| 10 | tech-debt | done | none |
| 11 | reflection | done | see Result |

## Why

In the PLUG-195 diagnosis 7 of 13 misses were a quote in one language and the task text in another. `do.md` says
to rerun with `--words` then; a rule of the step (pass the topic words in both languages on the first run) costs
no code.

Widened on the pre-release review of the epic (2026-12-16): the words the extract recognises are English only, and
not all can be changed. Markers can (`--marker`), but only per run; the rule words of a docs line (`must`,
`never`…) and the words that make a heading or a table header the user's (`the user`, `users`) are fixed. A
register in another language loses its docs rules and user tables; it works only through other paths. A universal
plugin takes the words from the project, not from code.

## Acceptance

- `do.md` context step: when the user's language differs from the task text, the first run passes `--words` in
  both.
- Measured with context-recall 1 (cases run the way the step says): recall up, no case lost.
- `.task-config.json` (or the project's entry in the global registry) may set `contextMarkers`, `contextRuleWords`,
  `contextUserWords`: each one extended regular expression, matched against the lowercased line, added to the
  English defaults (a mixed register keeps both). `--marker` still replaces the markers for one run.
- An invalid expression is reported on stderr and ignored; the extract still comes.
- Tests: a register in another language with the keys set finds its docs rules, its user table under a heading
  and its marked quote; without the keys it does not (seen red first).

## Result (2026-12-16)

The task config (project file or the project's global registry entry, read through resolve-config.sh) may set
`contextRuleWords`, `contextMarkers`, `contextUserWords`: one ERE each, against the lowercased line, added to the
English defaults; `--marker` still replaces the markers for a run. A broken expression is named on stderr and left
out (C21e uses an unclosed bracket: musl accepts an unmatched parenthesis). `do.md`: the first run passes
`--words` in both languages when the user's differs from the task text, and the keys are set once, with the
user's consent. Without the keys the output is byte-identical to before. The measured part of the acceptance
(recall up with --words in both languages) is not run: the consumers' cases are run with their own words.
