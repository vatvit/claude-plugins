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
printf 'Exports must run nightly; never export invoices on demand.\nA line about the ledger only.\nJust a line: export invoices.\n' > "$D/billing.md"
printf 'Invoices to the ledger always go through the export queue.\n' > "$D/sub/queue.md"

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
check "C9 the budget holds" "yes" "$([ "$(printf '%s\n' "$out" | sed '$d' | wc -c | tr -d ' ')" -le 300 ] && echo yes)"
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
lg() { bash "$CG" "$L/.tasks" TST "$@" 2>&1; }
out="$(lg 201)"
words="$(sect "the user's words (most" "$out")"
contains "C16 a quote whose marker line has no word, read with its next line" ".tasks/TST-207.md:6: (the user, 2026-12-02): *\"about that, the hero must stay centered\"*" "$words"
lacks "C16d the task's own file is not quoted: it is open anyway" "hero render must stay fast" "$out"
contains "C16b 'the user:' after a date is a marker" ".tasks/TST-208.md:6:" "$words"
contains "C16c 'The user, verbatim:' is a marker" ".tasks/TST-209.md:6:" "$words"
linked="$(sect "the user's words in linked tasks" "$out")"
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

report context
