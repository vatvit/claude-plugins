---
title: "task — context-gather.sh: measured recall, and the user's words found across languages (quotes in one language, task text in another)"
status: completed
type: feature
priority: high
tags: ["task-plugin"]
related: [PLUG-190]
created: 2026-12-15 10:00
---

# PLUG-195

## Workflow

| # | Step | Status | Notes |
|---|------|--------|-------|
| 1 | context | done | PLUG-190; the consumer field report |
| 2 | requirements | done | measure, then decide; no release before numbers |
| 3 | assessment | done | diagnosis: marker 3, words 10, links reach 7 of 13 |
| 4 | poc | done | variants 1+2, 2b, 1 measured on 15 golden cases |
| 5 | domain-lens | skipped | no domain terms |
| 6 | architecture | done | linked section + quote units in context-gather.sh |
| 7 | tests | done | context.test.sh C16-C18g, seen red; mutations red |
| 8 | subtasks | skipped | one release |
| 9 | implementation | done | task 1.10.0 |
| 10 | tech-debt | done | none; language and meaning-only links recorded as limits |
| 11 | reflection | done | do.md limits, plugin CLAUDE.md measured-recall rule |

## Why

Field report from a consumer project (2026-12-15). The user's goal for the context step: few tokens, and information
reliable enough to build on. PLUG-190 measured the cost (~1–2k tokens an extract); nothing measures whether the
extract holds what matters. A first check there: four tasks, each with one quote of the user known to bear on it
(each, when missed, had cost a reverted change or a wrong question to the user).

| case | extract | the quote found? |
|------|---------|------------------|
| A (quote in a sibling task) | ~1.5k tokens | yes |
| B (quote in the task itself) | ~1.8k | no — the task's own file is not searched; it is read anyway |
| C (quote in the plan task) | ~1.4k | **no** |
| D (quote in a sibling task) | ~1.2k | **no** |

Likely cause of the two misses: the user writes in one language (Russian), the task text is in another (English);
a hit needs a shared word. Recall on real cases: 1 of 3, on three cases, version not recorded: too thin to build on.

## Approach: measure, then decide; no release before the numbers (agreed 2026-12-15)

The user's concern: nothing unneeded or wrong in the public repo, and no versions going back and forth.

1. **Baseline, no release.** The consumer session runs with this repo's working copy
   (`claude --plugin-dir <this repo>/task`: session only, shadows the installed plugin, nothing published), collects
   10–15 golden cases (task id → a pattern that must appear in the extract, and why it matters; kept in that
   project), and measures recall and tokens on the current code.
2. **Variants, no release.** Tried here in the working copy, each measured there:
   - structural links: always the quotes of the task's epic and of the tasks in its `related:` / `deps:`, and a
     quote whose paragraph names the task id (language-free);
   - language: `do.md` tells Claude to rerun with `--words` translated into the user's language (Claude translates;
     the script stays mechanical); word-prefix matching for inflected languages;
   - what the extract cannot see (a sibling task with no link and no shared word) is said, not hidden behind
     "none found".
3. **Decide.** One release with only what moved the number, plus fixtures of the same shape in this repo (a quote in
   language A beside a note in language B; a ruling in a plan task); a recall harness in `scripts/test/` if it
   proved useful. If nothing helped: reject with the numbers, and ship only the honest "not covered" wording.

## Acceptance

- The numbers from steps 1–2 are recorded here (cases count, recall and tokens per variant), without naming the
  consumer project or its content.
- The release, if any, carries only variants that raised recall; the extract stays under ~3k tokens.

## Baseline (2026-12-15, task 1.9.0, consumer project, 15 golden cases)

| where the quote is | cases | quote in the extract | source task named |
|--------------------|-------|----------------------|-------------------|
| related task | 3 (RU/EN) + 1 milestone epic (EN/EN) | 2 of 4 | 3 of 4 |
| plan task, no link | 1 (RU/EN) | 0 | 1 |
| sibling in the same epic, no link | 4 (3 RU/EN, 1 EN/EN rejected) | 0 | 3 of 4 |
| task of another epic, no link | 3 (1 RU/EN, 2 EN/EN) | 0 | 2 of 3 |
| deps | 1 (EN/EN) | 0 | 1 |
| rule in docs | 2 (RU/EN, EN/EN) | 0 | 1 of 2 |

Recall 2 of 15 (13 %); the source task is named in 11 of 15 (73 %); extracts ~5.5 KB (~1.4k tokens). All six EN/EN
cases missed too: language is not the main cause. The extract usually names the right task (related, dependency)
but does not quote the deciding line from it. No case of an English quote in a Russian task (that project writes
tasks in English only).

## Why the 13 misses (2026-12-15, same set)

Each miss rerun with `--words` taken from the quote line itself (and with no budget):
- **marker not recognised: 3.** Two patterns not in the defaults (`the user: *"…"*` after a date, `The user, verbatim:`);
  in two cases the quote runs on to the next line, where the marker no longer is and the words are.
- **words did not match: 10.** Another language 7 (two of them one shared word where 2 are needed); same language,
  no shared word 2; one shared word where 2 are needed 1.
- **source reachable by links: 7 of 13** (related 2, deps 1, same epic 4); no link 4; docs 2.

Plan from this: variant 1 = markers + a quote read as its paragraph (marker line and its continuation);
variant 2 = the user's words from linked tasks (related, deps, the epic, tasks mentioning this one, same-epic
siblings last), in their own section, needing no shared word; variant 3 (language) only for what stays missed.

## Variant 1+2 measured (2026-12-15, same 15 cases)

Recall 10 of 15 (67 %, from 2), honestly ~9: one case was found through a copy of the quote the consumer session
had itself written into the epic a day earlier. Extract ~9.5 KB (from 5.5). Found: 5 by words (the wrapped-line read
helped), 5 in the linked section. Missed: 2 same-epic sources (the linked section was cut at 12 of 38–121 rows), 1
unlinked task in another epic, 1 related task whose quote is an old line (only the newest 3 kept), 1 docs rule with
one shared word. The linked section was 60–75 % noise: marker-only process lines, an epic's sub-task index lines,
the plan task reached through "mentions" in every extract, template lines copied into every sibling.

Variant 2b (precision), from those patterns: a marker with nothing said after it is no quote (and a marker line
ending in a colon takes the line after it, past one blank line); headings and index lines (`- ID: title (the user,
date)`) are no quotes; a line found in three tasks or more is a template; one line from a task that only mentions
this one; within a linked task a shared word first, then the newest; across tasks a shared word lifts a row.

## Variant 2b measured (2026-12-15): a regression

Recall 4 of 15 honest (+1 via the epic copy), from 9 in 1+2; linked rows on topic ~35–45 % (from 25–40 %). What
dropped the binding lines: 3 lines per linked task chosen by "shared word, then newest" (a cross-language binding
line shares no word, so newer lines win: 2 cases); 1 line per mentioning task (the mentioning task held the quote:
2 cases); the 12-row cap under the new order (3 cases). One more: the matched part sat on the wrapped line, past the
200-character cut. Conclusion: ranking heuristics inside a fixed row cap trade recall for precision; neither order
holds the binding line reliably, because what binds is meaning, not words.

## Released (2026-12-15, task 1.10.0)

Variant 1 (the 1+2 behaviour plus the noise filters that cannot drop a quote) and the task's own file left out
(its own lines had pushed a binding quote past the cap). Measured on the same 15 cases: **9 of 15 honest** (+1 found
only through a copy written by the consumer session), from 2 in 1.9.0; extracts 7–11 KB (~1.8–2.7k tokens), under
the ~3k target. Missed: 2 same-epic siblings (past the newest 3 or the cap), 1 unlinked task in another epic, 1
related task whose quote is older than its newest 3, 1 docs rule with one shared word.

- Quote units: a marker line with up to 3 continuing lines; a marker ending in a colon takes the next line, past one
  blank line. New default markers `the user:`, `The user, verbatim:`.
- "The user's words in linked tasks (no shared word needed)": related, deps (field or a dependency line), the epic,
  tasks mentioning this one, then same-epic siblings; the newest 3 per task; the link on each row; 280-character rows.
- Never quotes: headings, index lines `- ID: title (the user, date)`, a marker with nothing said, a line in 3+ tasks.
- Not done, measured: ranking by shared words and a 1-line cap for mentioning tasks (2b: 4 of 15). The ≥ 90 % target
  is out of reach for a word extract; the limits are written in `do.md` (rerun with `--words` in the user's
  language; open the linked tasks when the decision is risky).
- Tests: context.test.sh 69 cases, red before the code; each rule's mutation turns a case red. Host, `LC_ALL=C`,
  container, gawk, mawk green.

## Current State

Completed in task 1.10.0. Possible follow-up, only if it shows up as a frequent loss after release: pointers
(task + quote line numbers) for siblings instead of quoted rows.
