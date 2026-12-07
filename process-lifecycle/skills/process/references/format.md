---
title: Process definition format
description: How a process is written in a file and every rule `lint` checks. The single source for both.
---

# Process definition format (0.5)

A **definition** describes one process as a graph of **nodes**. A node says what it needs; the order is
derived from that, never written. A linear list of steps is the case where each node needs the one
before it.

## The file

One process per markdown file. Frontmatter, then one `###` section per node:

```markdown
---
process: plugin-release-one
version: 0.1
title: Release one plugin
inputs: [plugin, change]
outputs: [plugin-ready]
---

### bump
kind: question
level: L2
needs: [change]
options: patch | minor | major
default: minor
Which version jump? Propose one from the change.

### version
kind: action
level: L2
needs: [bump]
done: plugin.json and marketplace.json carry the same new version
```

**Frontmatter:**

| Key | Required | Meaning |
|---|---|---|
| `process` | yes | the process id |
| `version` | yes | the definition's version; a run pins it |
| `title` | no | a human name |
| `inputs` | no | what a run is given from outside; nodes may `need` and test them |
| `outputs` | no | what a run hands back |
| `review` | no | inputs whose change a human reviews: it makes nothing stale by itself, the run waits for the user to choose where rework starts (run.md, *Stale steps*) |

**A node** is a `### <id>` heading, then consecutive `key: value` lines, then free text: the
instruction. The key lines end at the first line that is not one (a blank line, a sentence). A
`### ` line inside a fenced code block is not a node. ` # …` after a value is a comment.

Ids (process and node) are lowercase letters, digits and `-`, starting with a letter or digit. A list
is `[a, b]` or `a, b`. Options are `a | b | c`.

## Node keys

| Key | For | Meaning |
|---|---|---|
| `kind` | all, required | `question` · `action` · `approval` · `call` · `map` · `wait` |
| `level` | `question`, `action`: required | automation level, `L0`–`L4` (below) |
| `needs` | all | node ids of this process, or its inputs, whose result this node uses |
| `when` | all | the node runs only if this condition holds; otherwise it is skipped |
| `run` | `call`, `map`: a process id (bare: in this file's library; another library's by full id, `company/release`); `L4`: the script | what is run |
| `each` | `map`, required | `<child input> in <list>`: the child input that gets each item, and the needed node or input holding the comma-separated list |
| `options` | `question`, `approval` | the possible answers or outcomes |
| `rework` | `approval` | outcomes (`a \| b`, among `options`) that mean another round: the run waits for the user to choose where rework starts |
| `ask` | `question`, `approval` | what the respondent is asked, in their own terms, on one line: `request` prints it instead of the node's text and leaves out the run's inputs and what an approval covers, which are the team's (run.md, *Other people*) |
| `default` | `question` | the proposed answer; may depend on earlier answers (below) |
| `by` | `approval`, required | who approves: `user` (the session's user) or a person's name |
| `from` | `question` | the person who answers, when it is not the session's user |
| `until` | `wait` | `YYYY-MM-DD` or `YYYY-MM-DD HH:MM`, UTC |
| `check` | `wait` | a script with plain arguments that passes when the wait is over |
| `done` | all | the checkable done-criterion |
| `out` | all | what the node produces, and where it goes |
| `on-fail` | all | `fail` · `retry N` · `escalate` (`call`/`map`: no `retry`) |

**Kinds:**
- `question` — an answer is asked for and recorded. Later `when` conditions read it.
- `action` — something is done.
- `approval` — a human approves. Always `L0`; `options` may name its outcomes (`accepted | changes`).
- `call` — runs the process named in `run` as a child; this node is done when the child is.
- `map` — runs the process named in `run` once per item of a list that a needed node produced.
- `wait` — waits for something outside the session: a time (`until`) or a condition a script checks
  (`check`). Exactly one of the two. It has no level.

A step that waits for a person is not a kind of its own: an approval `by` someone other than `user`, or
a question `from` someone, waits for them.

A child gets **only its own inputs**, filled by name: an input of the calling process, or the value of a
node the call/map needs (an answer, an outcome, the note an action was `done` with). A map's `each`
input gets the item instead.

```
### each
kind: map
needs: [plugins]
run: plugin-release-one
each: plugin in plugins          # plugin-release-one's input `change` comes from this process's input
```

**Levels** (the automation ladder): `L0` human · `L1` AI assists, human does · `L2` AI does, human
approves · `L3` AI does, human samples · `L4` script, no AI.

## Conditions (`when`)

```
<ref> = <value>          <ref> != <value>
… and …                  … or …          (and binds tighter than or)
```

`<ref>` is a `question` or `approval` node of the same process, or one of its `inputs`. `<value>` is one
word; when the node has `options`, one of them. Spaces around `=` and `!=` are required.

A **default** may depend on earlier answers: alternatives separated by `;`, each `<value>` or
`<value> if <condition>`. The first whose condition holds is proposed; end with a plain value as the
fallback. Its conditions follow the rules above, so the question must `need` what they read.

```
default: major if breaking = yes; minor
```

This is XLSForm's `relevant` (our `when`) and its dynamic defaults, cut down to answers by id: no
expressions, no functions, nothing a reviewer cannot read at a glance.

A condition reads **answers and data only**. "When the change is worth a line in the README" is a
judgement: write it as a `question` node (it then becomes visible and approvable) and test its answer.

## What `lint` checks

`lint` prints `file:line: ERROR <code> <message>` or `WARN`, and exits 1 when there is any error.

| Code | Level | Rule |
|---|---|---|
| `not-a-definition` | ERROR | a file given by name has no `process:` in its frontmatter (directories skip such files) |
| `frontmatter` | ERROR | `process` or `version` is missing |
| `bad-id` | ERROR | a process or node id breaks the id rule |
| `dup-process` | ERROR | two files define the same process id |
| `dup-node` | ERROR | two nodes of one process share an id |
| `kind` | ERROR | `kind` missing or unknown |
| `level` | ERROR | `level` missing on a question or action, unknown, or not `L0` on an approval |
| `needs` | ERROR | a `needs` entry is neither a node of the process nor one of its inputs |
| `cycle` | ERROR | nodes need each other in a loop |
| `when` | ERROR | a condition (in `when` or a `default`) does not parse — usually a judgement written as a condition |
| `when-ref` | ERROR | the condition reads something that is not a question, an approval or an input |
| `when-value` | ERROR | the value is not one of the read node's `options` |
| `when-order` | ERROR | the condition reads a node this node does not (transitively) need |
| `run` | ERROR | `call` / `map` without `run`, or naming a process not given to `lint` (a bare id is looked up in its own library only, with a hint naming the full ids it may mean); an `L4` node without `run` |
| `each` | ERROR | a `map` without `each: <input> in <list>`, its list not in `needs`, or its input not an input of the child |
| `child-input` | ERROR | a child's input that nothing fills: neither an input of the caller nor a node the call/map needs |
| `by` | ERROR | an approval without `by` |
| `review` | ERROR | a `review` entry is not an input of the process |
| `rework` | ERROR | `rework` on anything but an approval, on an approval without `options`, or naming an outcome not among them |
| `ask` | ERROR | `ask` on anything but a question or an approval |
| `from` | ERROR | `from` on anything but a question |
| `wait` | ERROR | a `wait` with neither or both of `until` and `check` |
| `until` | ERROR | `until` is not `YYYY-MM-DD` or `YYYY-MM-DD HH:MM` |
| `check` | ERROR | `check` holds a shell metacharacter (`;` `&` `$` `` ` `` `<` `>` `\|`): it must be a script with plain arguments |
| `default` | ERROR | a value of a question's `default` is not one of its `options` |
| `on-fail` | ERROR | `on-fail` is not `fail`, `retry N` or `escalate`; or a `call`/`map` asks to `retry` |
| `uncovered` | ERROR | an `L1`–`L3` node has no approval after it — in its process, or after every `call` / `map` that runs its process |
| `key` | WARN | an unknown key (a typo, or a key from a later format) |
| `approval-size` | WARN | one approval covers more than 20 AI nodes (a `map` child counted once): it risks becoming a rubber stamp |
| `depth` | WARN | `call` / `map` nest deeper than 3 levels |
| `recursion` | WARN | processes call each other in a loop |

**Coverage.** An approval covers every node it needs, directly or through other nodes. A process run by
`call` or `map` is covered from outside when an approval in the caller comes after the calling node.
