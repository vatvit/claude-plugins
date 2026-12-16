#!/usr/bin/env bash
# Tests for context-gather.sh (PLUG-190): the extract the `context` step reads before any work.
#
# Run: bash scripts/test/context.test.sh   (from the plugin root)
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

CG="$SC/context-gather.sh"
P="$TMP/proj"; T="$P/.tasks"; D="$P/docs"; mkdir -p "$T" "$D/sub"
cg() { bash "$CG" "$T" TST "$@" 2>&1; }
# sect <title> <output> -> the lines of that section
sect() { printf '%s\n' "$2" | awk -v t="== $1" 'index($0, t) == 1 { on = 1; next } /^== / { on = 0 } on && NF'; }

task() { # task <num> <status> <title> [tags] [deps]   (stdin: body)
    { printf -- '---\ntitle: "%s"\nstatus: %s\n' "$3" "$2"
      [ -n "${4:-}" ] && printf 'tags: [%s]\n' "$4"
      [ -n "${5:-}" ] && printf 'deps: [%s]\n' "$5"
      printf -- '---\n\n'; cat; } > "$T/TST-$1.md"
}
task 001 approved "Export invoices to the ledger" '"billing"' "TST-002" <<'X'
## Why

Blocked until FIN-77 lands on the finance side.
X
task 002 in-progress "Ledger schema for invoices" '"billing"' </dev/null
task 003 rejected "Export invoices as spreadsheet" </dev/null
task 004 completed "Pick a logo colour" <<'X'
The user said: invoices must export nightly, never on demand.
X
task 005 proposed "Audit trail" <<'X'
Older note. The user said: the ledger export waits for the audit.
X
task 006 proposed "Unrelated chores" <<'X'
The user said: tidy the office.
X
task 007 proposed "Ledger import" <<'X'
Mentions TST-001 as the source.
X
printf 'Exports must run nightly; never export invoices on demand.\nA line about the ledger only.\nJust a line: export invoices.\nThe user said: invoices go out signed by the ledger.\nThe user said: the office closes at six.\n' > "$D/billing.md"
printf 'Invoices to the ledger always go through the export queue.\n' > "$D/sub/queue.md"
printf 'billing.md — invoices must reach the ledger\n' > "$D/_index.md"
printf 'flowchart LR\n  A[invoices must reach the ledger] --> B\n' > "$D/flow.diagram.md"
printf 'Intro.\n\n```mermaid\nflowchart LR\n  X[the ledger never takes invoices twice] --> Y\n```\n\n- [notes](notes.md) — the ledger only takes signed invoices\n' > "$D/sub/flow.md"
printf -- '---\ndescription: invoices must reach the ledger\n---\n\n## Invoices never skip the ledger\n' > "$D/fm.md"
printf '# Decisions\n\n## The user\x27s answers that shaped it\n\n| Question | His answer | So |\n|---|---|---|\n| Q1 | "invoices close the ledger day" | done |\n\n## Fields\n\n| Question | His answer | So |\n|---|---|---|\n| Q2 | "invoices ledger fields" | done |\n' > "$D/shaped.md"
printf '| Ledger invoices question | The user\x27s words | Status |\n|---|---|---|\n| Q1 | "invoices carry the ledger stamp" | agreed |\n\n| Field | Source |\n|---|---|\n| invoices ledger id | the export |\n' > "$D/answers.md"

out="$(cg 1)"
echo "== a task =="
contains "C1 head names the task, status, epic" 'context for TST-001: "Export invoices to the ledger" [approved]' "$out"
contains "C1b words come from the title and tags" "words: export invoices ledger billing" "$out"
check "C2 the user's words: quotes with the words, best first, newest on a tie" \
  ".tasks/TST-005.md:6: Older note. The user said: the ledger export waits for the audit.|.tasks/TST-004.md:6: The user said: invoices must export nightly, never on demand." \
  "$(sect "the user's words (most" "$out" | paste -sd'|' -)"
lacks "C2b a quote without the words is left out" "tidy the office" "$out"
rel="$(sect "related tasks" "$out")"
contains "C3 a related task with its status" "TST-002   in-progress Ledger schema for invoices" "$rel"
contains "C3b a rejected task is flagged as a decision" "TST-003   REJECTED    Export invoices as spreadsheet   — a rejection is a decision" "$rel"
contains "C3c a task that mentions this one" "TST-007   proposed    Ledger import   (mentions TST-001)" "$rel"
lacks "C3d an unrelated task is left out" "TST-006" "$rel"
dep="$(sect "dependencies" "$out")"
contains "C4 a deps: id with its status" "TST-002   in-progress Ledger schema for invoices   (deps:)" "$dep"
contains "C4b another tracker's id is never guessed" "FIN-77    another tracker: state unknown, do not guess   (.tasks/TST-001.md:10)" "$dep"
rules="$(sect "rules in the docs" "$out")"
contains "C5 a rule line with the words" "docs/billing.md:1: Exports must run nightly; never export invoices on demand." "$rules"
contains "C5b docs are read recursively" "docs/sub/queue.md:1: Invoices to the ledger always go through the export queue." "$rules"
lacks "C5c a line with no rule word is not a rule" "Just a line" "$rules"
contains "C5d the user's words in a doc count, rule word or not (PLUG-205)" "docs/billing.md:4: The user said: invoices go out signed by the ledger." "$rules"
lacks "C5e but only with the words" "office closes" "$rules"
contains "C5f a row of a table whose header names the user is the user's words" 'docs/answers.md:3: | Q1 | "invoices carry the ledger stamp" | agreed |' "$rules"
lacks "C5g a row of any other table is not" "invoices ledger id" "$rules"
contains "C5m a table under a heading that names the user holds the user's words" 'docs/shaped.md:7: | Q1 | "invoices close the ledger day" | done |' "$rules"
lacks "C5o a doc's frontmatter is no rule" "docs/fm.md:2" "$rules"
contains "C5p a heading can be a rule" "docs/fm.md:5: ## Invoices never skip the ledger" "$rules"
lacks "C5n the next heading ends it" "invoices ledger fields" "$rules"
lacks "C5h a generated index is no rule (PLUG-200)" "_index.md" "$rules"
lacks "C5i a diagram file is no rule" "flow.diagram.md" "$rules"
lacks "C5j a line inside a code fence is no rule" "never takes invoices twice" "$rules"
lacks "C5k a link-list line is an index, no rule" "only takes signed invoices" "$rules"
lacks "C5l a table header is no rule and no quote" "Ledger invoices question" "$rules"

echo "== a topic, narrowing, budget =="
out="$(cg "nightly export")"
contains "C6 a topic gives its own words" "words: nightly export" "$out"
contains "C6b and finds by them" ".tasks/TST-004.md:6:" "$out"
out="$(cg 1 --words "audit")"
check "C7 --words replaces the words" "words: audit" "$(printf '%s\n' "$out" | sed -n 2p)"
out="$(cg 1 --max 1)"
contains "C8 a full section says how many more" "… 1 more; narrow it: --words \"" "$out"
contains "C8b and counts what it shows" "== the user's words (most words first, then newest) (1 of 2)" "$out"
out="$(cg 1 --budget 300)"
check "C9 the budget holds (a fifth more for the pointers)" "yes" "$([ "$(printf '%s\n' "$out" | sed '$d' | wc -c | tr -d ' ')" -le 360 ] && echo yes)"
contains "C9b a cut extract says so" "… extract cut at 300 bytes; narrow it: --words" "$out"
out="$(cg 1 --marker 'mentions')"
contains "C10 --marker replaces the markers" ".tasks/TST-007.md:6: Mentions TST-001 as the source." "$(sect "the user's words (most" "$(cg 1 --marker 'mentions' --words 'source')")"
cg 1 --marker '([' >/dev/null; check "C11 a broken --marker is an error" "2" "$?"
cg 1 --max x >/dev/null; check "C11b --max takes a number" "2" "$?"
cg 1 --bogus >/dev/null; check "C11c an unknown option is an error" "2" "$?"
bash "$CG" "$TMP/none" TST 1 >/dev/null 2>&1; check "C11d a missing tasks folder is an error" "2" "$?"

echo "== text =="
task 020 proposed "Звіт для бухгалтерії" </dev/null
task 021 proposed "Нічний експорт" <<'X'
The user said: звіт щоночі, не на вимогу.
X
out="$(cg 20)"
contains "C12 UTF-8 words are kept whole" "words: звіт бухгалтерії" "$out"
contains "C12b and found" ".tasks/TST-021.md:6: The user said: звіт щоночі, не на вимогу." "$out"
long="$(i=0; while [ $i -lt 150 ]; do printf 'я'; i=$((i+1)); done)"
printf 'The user said: export invoices %s\n' "$long" >> "$T/TST-004.md"
line="$(cg 1 | grep 'TST-004.md:7:')"
check "C13 a long line is cut on a character, with an ellipsis" "yes" \
  "$(printf '%s' "$line" | grep -q '…$' && [ "$(printf '%s' "$line" | LC_ALL=C awk '{ print length($0) }')" -le 230 ] && echo yes)"
echo "== common words (PLUG-194) =="
# A register where a product name is in most titles: it says nothing about any one task.
Q="$TMP/common"; mkdir -p "$Q/.tasks"
ct() { printf -- '---\ntitle: "%s"\nstatus: proposed\n---\n\n' "$2" > "$Q/.tasks/TST-$1.md"; cat >> "$Q/.tasks/TST-$1.md"; }
ct 101 "acme widget: colour picker for the palette swatches" </dev/null
ct 102 "acme widget: install from the store" <<'X'
The user said: the acme widget installs from the store only.
X
ct 103 "acme widget: presets" <<'X'
The user said: the colour picker shows the palette first.
X
ct 104 "acme widget: speed" <<'X'
The user said: the acme picker must open fast.
X
ct 105 "acme widget: naming" <<'X'
The user said: palette names are free text.
X
for n in 106 107 108 109 110; do ct $n "acme widget: chore $n" </dev/null; done
ct 111 "Logo" </dev/null; ct 112 "Fonts" </dev/null
qg() { bash "$CG" "$Q/.tasks" TST "$@" 2>&1; }
out="$(qg 101)"
contains "C15 a word in the titles of most tasks is not a topic word" "words: colour picker palette swatches" "$out"
contains "C15b it is named, and counts as one word with the other common ones" "common, together one word: acme widget (--words to choose the words)" "$out"
quotes="$(sect "the user's words (most" "$out")"
lacks "C15c the common pair no longer pulls in an off-topic quote" "installs from the store" "$quotes"
contains "C15j a common word with one topic word still makes two" ".tasks/TST-104.md:6: The user said: the acme picker must open fast." "$quotes"
contains "C15d an on-topic quote still comes" ".tasks/TST-103.md:6: The user said: the colour picker shows the palette first." "$quotes"
out="$(qg 101 --words "acme widget store")"
contains "C15e --words keeps a common word" "words: acme widget store" "$out"
lacks "C15f and sets none apart" "common, together" "$out"
contains "C15k narrowing drops the common words first" '--words "colour picker palette swatches"' "$(qg 101 --max 0)"
lacks "C15l the common words count as one word toward a long list, so one topic word alone is not enough" \
  "palette names are free" "$(sect "the user's words (most" "$(qg "acme colour picker palette")")"
out="$(qg "acme widget")"
lacks "C15m when every word is common none is set apart" "common, together" "$out"
contains "C15n and they still find" "installs from the store" "$out"
contains "C15h --common 100 keeps every word" "words: acme widget colour picker palette swatches" "$(qg 101 --common 100)"
qg 101 --common x >/dev/null; check "C15i --common takes a number" "2" "$?"
contains "C15g a register too small to tell keeps every word" "words: export invoices ledger billing" "$(cg 1)"

echo "== linked tasks and quote shapes (PLUG-195) =="
L="$TMP/linked"; mkdir -p "$L/.tasks"
lt() { # lt <num> <frontmatter lines> (stdin: body)
    { printf -- '---\n%b---\n\n' "$2"; cat; } > "$L/.tasks/TST-$1.md"; }
lt 200 'title: "Film"\nstatus: in-progress\ntype: epic\nepic-name: film\n' <<'X'
The user, verbatim: кадр всегда тёплый.
- TST-204: Storyboard (the user, 2026-12-01)
X
lt 201 'title: "Render the hero shot"\nstatus: approved\nepic: film\nrelated: [TST-202, TST-213]\ndeps: [TST-203]\n' <<'X'
Waits until TST-211 is done.
X
lt 213 'title: "Framing"\nstatus: completed\n' <<'X'
Per the user's call.

The user, 2026-10-09 (verbatim):

  «держи кадр»

### Not the user's call

### Decision: keep the hero centred (the user's call)
X
printf 'The user said: the hero render must stay fast.\n' >> "$L/.tasks/TST-201.md"
lt 202 'title: "Colour grading"\nstatus: completed\n' <<'X'
The user said: никаких теней.
The user said: и без бликов.
X
lt 203 'title: "Lens choice"\nstatus: completed\n' <<'X'
2026-12-01 — the user: *"keep the lens wide,
  and never crop the face"*

The user said: the hero shot opens the film.
X
lt 204 'title: "Storyboard"\nstatus: proposed\nepic: film\n' <<'X'
The user said: sibling ruling here.
The verdict below, in the user's words.
X
lt 211 'title: "Fonts"\nstatus: completed\n' <<'X'
The user said: serif only.
X
lt 205 'title: "Invoices"\nstatus: proposed\n' <<'X'
The user said: unrelated ruling there.
X
lt 206 'title: "Audio mix"\nstatus: proposed\n' <<'X'
After TST-201 lands. The user decided: mention ruling.
The user said: plan ruling two.
X
lt 207 'title: "Camera rig"\nstatus: proposed\n' <<'X'
(the user, 2026-12-02): *"about that,
  the hero must stay centered"*
X
lt 208 'title: "Set dressing"\nstatus: proposed\n' <<'X'
2026-12-03 — the user: *"the hero faces left"*
X
lt 209 'title: "Lighting"\nstatus: proposed\n' <<'X'
The user, verbatim: the hero light is warm.
The verdict below, in the user's words.
X
lt 214 'title: "Props"\nstatus: proposed\n' <<'X'
The user said: props stay wooden.
X
lt 215 'title: "Titles"\nstatus: proposed\nepic: TST-200\n' <<'X'
The user said: titles stay small.
X
printf 'Props as in TST-214.\n' >> "$L/.tasks/TST-201.md"
lg() { bash "$CG" "$L/.tasks" TST "$@" 2>&1; }
out="$(lg 201)"
words="$(sect "the user's words (most" "$out")"
contains "C16 a quote whose marker line has no word, read with its next line" ".tasks/TST-207.md:6: (the user, 2026-12-02): *\"about that, the hero must stay centered\"*" "$words"
lacks "C16d the task's own file is not quoted: it is open anyway" "hero render must stay fast" "$out"
contains "C16b 'the user:' after a date is a marker" ".tasks/TST-208.md:6:" "$words"
contains "C16c 'The user, verbatim:' is a marker" ".tasks/TST-209.md:6:" "$words"
linked="$(sect "the user's words in linked tasks" "$out")"
contains "C19 a task named in this task's body is linked" ".tasks/TST-214.md:6: The user said: props stay wooden.   (named here)" "$linked"
contains "C17 a related task's quote, no shared word needed" ".tasks/TST-202.md:6: The user said: никаких теней.   (related)" "$linked"
contains "C17b a dependency's quote, read with its next line" ".tasks/TST-203.md:6: 2026-12-01 — the user: *\"keep the lens wide, and never crop the face\"*   (deps)" "$linked"
contains "C17c the epic's quote" ".tasks/TST-200.md:8: The user, verbatim: кадр всегда тёплый.   (epic)" "$linked"
contains "C17d a task that mentions this one" ".tasks/TST-206.md:7: The user said: plan ruling two.   (mentions TST-201)" "$linked"
contains "C17e a sibling in the same epic, last" ".tasks/TST-204.md:7: The user said: sibling ruling here.   (same epic)" "$(printf '%s\n' "$linked" | tail -1)"
lacks "C17f an unlinked task's quote is not in it" "unrelated ruling" "$out"
contains "C17g a linked task's quote with the words is in the first section" ".tasks/TST-203.md:9: The user said: the hero shot opens the film." "$words"
lacks "C17k and is not repeated in the linked one" "opens the film" "$linked"
contains "C17l a dependency named only in the task's text" ".tasks/TST-211.md:6: The user said: serif only.   (deps)" "$linked"
contains "C17m two quotes on adjacent lines stay two" ".tasks/TST-202.md:7: The user said: и без бликов.   (related)" "$linked"
check "C17h a topic, not a task, has no linked section" "" "$(sect "the user's words in linked tasks" "$(lg "hero shot")")"
lt 210 'title: "Long thread"\nstatus: proposed\nepic: film\n' <<'X'
The user said: first long ruling.

The user said: second long ruling.

The user said: third long ruling.

The user said: fourth, the newest.
The verdict below, in the user's words.
X
linked="$(sect "the user's words in linked tasks" "$(lg 201)")"
lacks "C17i at most three quotes from one linked task: the oldest goes" "first long ruling" "$linked"
out="$(lg 201)"; linked="$(sect "the user's words in linked tasks" "$out")"
lacks "C18 a marker with nothing after it is no quote" "Per the user's call" "$linked"
contains "C18b a marker line ending in a colon is read past one blank line" ".tasks/TST-213.md:8: The user, 2026-10-09 (verbatim): «держи кадр»   (related)" "$linked"
lacks "C18c a heading is no quote" "Not the user" "$out"
lacks "C18c2 not even one with words in it" "keep the hero centred" "$out"
lacks "C18b2 the quote after the colon is not shown twice" "TST-213.md:10:" "$out"
lacks "C18d an index line (- ID: title (the user, date)) is no quote" "Storyboard (the user" "$out"
check "C18g a linked row keeps a wrapped quote to 280 characters" "yes" "$(printf '%s\n' "$linked" | grep -q 'never crop the face' && echo yes)"
lacks "C18e a line repeated in three tasks is a template, no quote" "verdict below" "$out"
contains "C18f a task that only mentions this one gives its quotes like any linked task" "mention ruling.   (mentions TST-201)" "$linked"
contains "C17j the newest stay" "fourth, the newest" "$(sect "the user's words in linked tasks" "$(lg 201)")"

sums() { find "$P" -type f | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done; }
before="$(sums)"; cg 1 >/dev/null; cg "export" --max 1 >/dev/null
check "C14 nothing is written" "$before" "$(sums)"

echo "== an epic links its sub-tasks (PLUG-204) =="
ep="$(sect "the user's words in linked tasks" "$(lg 200)")"
contains "C19b an epic's sub-task, by epic-name" ".tasks/TST-204.md:7: The user said: sibling ruling here.   (sub-task)" "$ep"
contains "C19c an epic's sub-task, by the epic's id" ".tasks/TST-215.md:7: The user said: titles stay small.   (sub-task)" "$ep"
lacks "C19d a task outside the epic is no sub-task" "TST-205" "$ep"
ti="$(sect "the user's words in linked tasks" "$(lg 215)")"
contains "C19e a task whose epic: is the epic's id links the epic" ".tasks/TST-200.md:8: The user, verbatim: кадр всегда тёплый.   (epic)" "$ti"
echo "== pointers to the words that did not fit (PLUG-201) =="
mkdir -p "$L/docs/film"
printf 'The user said: grain stays visible.\n' > "$L/docs/film/look.md"
printf 'Notes for TST-201.\n\nThe user said: lens caps stay on.\nThe user said: the hero render stays sharp.\n' > "$L/docs/names.md"
printf 'Epic TST-200 notes.\nThe user said: colour stays warm.\n' > "$L/docs/epic.md"
printf 'See [the look](film/look.md).\nThe user said: links carry weight.\n' > "$L/docs/links.md"
printf 'Notes for TST-2011.\nThe user said: unrelated far away.\n' > "$L/docs/far.md"
printf 'Notes for TST-201.\nThe user said: TST-200 keeps its colour.\n' > "$L/docs/both.md"
printf 'TST-201: the hero render must stay sharp, %s end.\n' "$(printf 'x%.0s' $(seq 1 200))" > "$L/docs/trunc.md"
{ for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do printf 'The user said: filler %s.\n' "$i"; done
  printf '\nRuling for TST-201: props stay in frame.\nTST-201 too: the hero render must stay sharp.\n'; } > "$L/docs/long.md"
out="$(lg 201)"; ptr="$(sect "more of the user's words" "$out")"
contains "C20 a linked task's older quote is pointed to, not dropped" ".tasks/TST-210.md: lines 7, 14   (same epic)" "$ptr"
contains "C20b a doc that names the task points to its quotes" "docs/names.md: line 1   (these lines name TST-201); line 3   (in a doc naming TST-201)" "$ptr"
contains "C20c a doc that names the epic's id" "docs/epic.md: line 1   (these lines name the epic); line 2   (in a doc naming the epic)" "$ptr"
contains "C20d a doc in the epic's folder" "docs/film/look.md: line 1   (in the epic's folder)" "$ptr"
contains "C20e a doc that links into the epic's folder" "docs/links.md: line 2   (links to the epic's folder)" "$ptr"
lacks "C20f an id that only starts like the task's is no name" "far.md" "$ptr"
check "C20s a doc is one row: its naming lines and its quotes are parts of it, not rows of the cap" "1" "$(printf '%s\n' "$ptr" | grep -c '^docs/names.md:')"
contains "C20u in a long doc, the line naming the task comes first, not lost behind its other quotes" "docs/long.md: line 16   (these lines name TST-201); lines 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, … 4 more   (in a doc naming TST-201)" "$ptr"
contains "C20x a line naming the task with the words and a rule word is still a rule" "docs/long.md:17:" "$(sect "rules in the docs" "$out")"
contains "C20y in a doc naming the task, a quote naming the epic stays reachable" "docs/both.md: line 1   (these lines name TST-201); line 2   (in a doc naming TST-201)" "$ptr"
contains "C20z a line naming the task shown cut short is pointed to as well" "docs/trunc.md: line 1   (these lines name TST-201)" "$ptr"
R="$TMP/rules"; mkdir -p "$R/.tasks" "$R/docs"; printf -- '---\ntitle: "Nightly exports"\nstatus: proposed\n---\n\nBody.\n' > "$R/.tasks/TST-001.md"
printf 'Exports must never run on demand, nightly.\nTST-001: nightly exports must run.\n' > "$R/docs/r.md"
m1="$(bash "$CG" "$R/.tasks" TST 001 --max 1 2>&1)"
contains "C20ab a naming line the rules section had no room for is pointed to" "docs/r.md: line 2   (these lines name TST-001)" "$(sect "more of the user's words" "$m1")"
lacks "C20ac a line the rules section printed whole is not pointed to again" "line 1" "$(sect "more of the user's words" "$m1")"
printf 'Exports must never run on demand, nightly.\nExports must run nightly, %s.\nTST-001: nightly exports must run.\n' "$(printf 'y%.0s' $(seq 1 150))" > "$R/docs/r.md"
b1="$(bash "$CG" "$R/.tasks" TST 001 --budget 560 2>&1)"
contains "C20ad a line the budget cut from the rules section is pointed to" "docs/r.md: line 3   (these lines name TST-001)" "$(sect "more of the user's words" "$b1")"
contains "C20k a doc line with the words is in the docs section" "docs/names.md:4:" "$(sect "rules in the docs" "$out")"
lacks "C20l and is not pointed to again" "docs/names.md: lines" "$ptr"
lacks "C20g a line shown above is not pointed to again" "TST-202.md" "$ptr"
out="$(lg 201 --max 2)"; ptr="$(sect "more of the user's words" "$out")"
contains "C20h rows past the cap become pointers, lines of one task together" ".tasks/TST-202.md: lines 6, 7   (related)" "$ptr"
lacks "C20i the cut section names no narrowing for links" "more; narrow it" "$(sect "the user's words in linked tasks" "$out")"
out="$(lg 201 --max 1)"; ptr="$(sect "more of the user's words" "$out")"
check "C20m the pointer section holds three times the cap: rows are a line each" "3" "$(printf '%s\n' "$ptr" | grep -c ': line')"
ptr="$(sect "more of the user's words" "$(lg 201 --max 4)")"
contains "C20r a row lists its lines in file order, whichever cut they came from" ".tasks/TST-210.md: lines 7, 9, 11, 13, 14   (same epic)" "$ptr"
ptr="$(sect "more of the user's words" "$(lg 201)")"
contains "C20n a line repeated in three tasks is no quote, but is pointed to: a copied ruling stays reachable" ".tasks/TST-204.md: lines 7, 8   (same epic)" "$ptr"
out="$(lg 201 --budget 900)"
contains "C20o a cut extract still has its pointers: they get a budget of their own" ": line" "$(sect "more of the user's words" "$out")"
check "C20p the pointers keep to a fifth of the budget" "yes" "$([ "$(printf '%s\n' "$out" | sed '$d' | wc -c | tr -d ' ')" -le 1080 ] && echo yes)"
contains "C20q and the cut is still reported" "… extract cut at 900 bytes" "$out"
check "C20j a topic has no pointers" "" "$(sect "more of the user's words" "$(lg "hero shot")")"

echo "== a hub, a task that names many tasks, weighs as a sibling (PLUG-200) =="
H="$TMP/hub"; mkdir -p "$H/.tasks"
ht() { { printf -- '---\n'; printf "$2"; printf -- '---\n\n'; cat; } > "$H/.tasks/TST-$1.md"; }
ht 301 'title: "Render the hero shot"\nstatus: approved\n' </dev/null
ht 302 'title: "Audio mix"\nstatus: proposed\n' <<'X'
Waits on TST-301. The user said: the mix waits for the final cut.
X
{ printf 'Plan: TST-301'; for i in 320 321 322 323 324 325 326 327 328 329 330 331; do printf ', TST-%s' "$i"; done
  printf '.\nThe user said: the plan ships in three waves.\n'; } | ht 310 'title: "Roadmap plan"\nstatus: proposed\n'
for i in 320 321 322 323 324 325 326 327 328 329 330 331; do ht "$i" 'title: "Prop list"\nstatus: proposed\n' </dev/null; done
hg() { bash "$CG" "$H/.tasks" TST "$@" 2>&1; }
out="$(hg 301 --max 1)"; linked="$(sect "the user's words in linked tasks" "$out")"
contains "C22 a task that names a few tasks still mentions this one" "the mix waits for the final cut.   (mentions TST-301)" "$linked"
lacks "C22b a hub's quote falls behind it" "three waves" "$linked"
contains "C22c and is pointed to, not lost" ".tasks/TST-310.md: line 7   (a hub naming 13 tasks mentions TST-301)" "$(sect "more of the user's words" "$out")"
rel="$(sect "related tasks" "$(hg 301)")"
check "C22d in related tasks the hub comes after the task that mentions this one" "TST-302 TST-310" "$(printf '%s\n' "$rel" | awk '{ printf "%s%s", (NR > 1 ? " " : ""), $1 }')"
rm "$H"/.tasks/TST-32[0-9].md "$H"/.tasks/TST-33[01].md
contains "C22e a register under ten tasks is too small to tell a hub" "three waves.   (mentions TST-301)" "$(sect "the user's words in linked tasks" "$(hg 301)")"
echo "== bold labels, over-wide markers, shared openings (PLUG-200) =="
N="$TMP/noise"; mkdir -p "$N/.tasks"
nt() { { printf -- '---\ntitle: "%s"\nstatus: proposed\n---\n\n' "$2"; cat; } > "$N/.tasks/TST-$1.md"; }
nt 401 "Render the hero shot" <<'X'
Related: TST-402, TST-403, TST-404, TST-405, TST-406, TST-407, TST-410.
X
nt 402 "Scene edge" <<'X'
**The Scene Edge** (the user, 2026-10-18)
- TST-408: walkable ground plus a decorated edge
- TST-409: the void drawn black

**The Lens** (the user, 2026-10-19)
keep the lens wide on every hero shot

**The user, 2026-10-20 (verbatim):** «the hero never leaves the frame»
X
nt 403 "Materials" <<'X'
Whether glass stays clear is open for the user; until then each material says "clear".
Glass, for the user, not decided here: whether it should tint.
Tint, for the user who hasn’t decided: whether it should be warm.
The user's cabinet said: glass stays clear in the hero shot.
X
nt 404 "Pixel steps" <<'X'
Closed at the user's pause-and-close review: the pixel steps are fixed, and the shade moved on.
X
nt 405 "Face shadow" <<'X'
Closed at the user's pause-and-close review: the face shadow follows the light. The user, 2026-12-13: «softer under the nose».
X
nt 406 "Nose" <<'X'
Closed at the user's pause-and-close review. Everything is committed, and the folds were accepted as «good enough».
X
nt 407 "Cloth" <<'X'
The user said: the cloth stays matte.
X
nt 410 "Nostril" <<'X'
Closed at the user's pause-and-close review: slices pushed. The user said the nostril ring stays thin.
X
ng() { bash "$CG" "$N/.tasks" TST "$@" --marker '«' --marker 'the user said' --marker 'the user, 20[0-9][0-9]-' --marker "the user's" 2>&1; }
out="$(bash "$CG" "$N/.tasks" TST 401 2>&1)"; linked="$(sect "the user's words in linked tasks" "$out")"
lacks "C23 a bold heading that names a thing, dated by the user, is no quote" "Scene Edge" "$linked"
contains "C23b a bold heading's quote on the next line is read" "TST-402.md:10: **The Lens** (the user, 2026-10-19) keep the lens wide" "$out"
contains "C23c a bold marker label followed by its quote stays a quote" "TST-402.md:13: **The user, 2026-10-20 (verbatim):** «the hero never leaves the frame»" "$out"
lacks "C24 a marker does not reach past a semicolon" "each material says" "$out"
lacks "C24b a negated marker is no marker" "not decided here" "$out"
lacks "C24c a curly apostrophe negates too" "hasn’t decided" "$out"
contains "C24d a word ending in n-t is no negation" "cabinet said" "$out"
out="$(ng 401)"; linked="$(sect "the user's words in linked tasks" "$out")"
lacks "C25 a shared opening with nothing of the user after it is no quote" "pixel steps are fixed" "$linked"
contains "C25b it is pointed to" ".tasks/TST-404.md: line 6" "$(sect "more of the user's words" "$out")"
contains "C25c the shared opening with the user's words after it stays a quote" "softer under the nose" "$linked"
contains "C25d and with a quoted span after it" "good enough" "$linked"
contains "C25f and with a marker, no quote marks, after it" "nostril ring stays thin" "$linked"
contains "C25e a plain marker repeated everywhere is no shared opening" "the cloth stays matte" "$linked"
echo "== the words of the project, in its language (PLUG-202) =="
U="$TMP/lang"; mkdir -p "$U/.tasks" "$U/docs"
printf -- '---\ntitle: "Ночной экспорт счетов"\nstatus: proposed\n---\n\nТело.\n' > "$U/.tasks/TST-001.md"
printf -- '---\ntitle: "Другое"\nstatus: proposed\n---\n\nПользователь сказал: ночной экспорт идёт пакетом.\n' > "$U/.tasks/TST-002.md"
printf 'Экспорт счетов никогда не идёт днём.\n\n## Ответы пользователя\n\n| Вопрос | Ответ |\n|---|---|\n| Q1 | экспорт ночной, подтверждено |\n' > "$U/docs/a.md"
lu() { bash "$CG" "$U/.tasks" TST 001 2>&1; }
out="$(lu)"
lacks "C21 without the words of the project, a rule in its language is not seen" "docs/a.md:1:" "$out"
lacks "C21g nor a quote marked in its language" "TST-002.md:6" "$out"
lacks "C21h nor its user table" "docs/a.md:7:" "$out"
printf '{"tasksDir": ".tasks", "prefix": "TST", "contextRuleWords": "никогда|нельзя", "contextUserWords": "пользовател", "contextMarkers": "пользователь сказал"}\n' > "$U/.task-config.json"
out="$(lu)"
contains "C21b contextRuleWords: a docs line with a rule word of the project" "docs/a.md:1: Экспорт счетов никогда не идёт днём." "$(sect "rules in the docs" "$out")"
contains "C21c contextUserWords: a table under a heading naming the user, in the language of the project" "docs/a.md:7: | Q1 | экспорт ночной, подтверждено |" "$(sect "rules in the docs" "$out")"
contains "C21d contextMarkers: the quote of the user, marked in the language of the project" ".tasks/TST-002.md:6: Пользователь сказал: ночной экспорт идёт пакетом." "$(sect "the user's words (most" "$out")"
printf '{"tasksDir": ".tasks", "prefix": "TST", "contextRuleWords": "никогда[a"}\n' > "$U/.task-config.json"
err="$(bash "$CG" "$U/.tasks" TST 001 2>&1 >/dev/null)"; out="$(bash "$CG" "$U/.tasks" TST 001 2>/dev/null)"
contains "C21e a broken expression is named on stderr" "contextRuleWords" "$err"
contains "C21f and the extract still comes" "context for TST-001" "$out"
report context
