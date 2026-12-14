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
  "$(sect "the user's words" "$out" | paste -sd'|' -)"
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
contains "C10 --marker replaces the markers" ".tasks/TST-007.md:6: Mentions TST-001 as the source." "$(sect "the user's words" "$(cg 1 --marker 'mentions' --words 'source')")"
cg 1 --marker '([' >/dev/null; check "C11 a broken --marker is an error" "2" "$?"
cg 1 --max x >/dev/null; check "C11b --max takes a number" "2" "$?"
cg 1 --bogus >/dev/null; check "C11c an unknown option is an error" "2" "$?"
bash "$CG" "$TMP/none" TST 1 >/dev/null 2>&1; check "C11d a missing tasks folder is an error" "2" "$?"

echo "== text =="
task 020 proposed "Звіт для бухгалтерії" <<'X'
The user said: звіт щоночі, не на вимогу.
X
out="$(cg 20)"
contains "C12 UTF-8 words are kept whole" "words: звіт бухгалтерії" "$out"
contains "C12b and found" ".tasks/TST-020.md:6: The user said: звіт щоночі, не на вимогу." "$out"
long="$(i=0; while [ $i -lt 150 ]; do printf 'я'; i=$((i+1)); done)"
printf 'The user said: export invoices %s\n' "$long" >> "$T/TST-004.md"
line="$(cg 1 | grep 'TST-004.md:7:')"
check "C13 a long line is cut on a character, with an ellipsis" "yes" \
  "$(printf '%s' "$line" | grep -q '…$' && [ "$(printf '%s' "$line" | LC_ALL=C awk '{ print length($0) }')" -le 230 ] && echo yes)"
sums() { find "$P" -type f | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done; }
before="$(sums)"; cg 1 >/dev/null; cg "export" --max 1 >/dev/null
check "C14 nothing is written" "$before" "$(sums)"

report context
