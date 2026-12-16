#!/usr/bin/env bash
# Tests for set-step.sh — the one writer of a task's workflow table (PLUG-192).
#
# Run: bash scripts/test/step.test.sh   (from the plugin root)
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

D="$TMP/tasks"; mkdir -p "$D"
F="$D/TST-001.md"
S() { bash "$SC/set-step.sh" "$D" TST "$@"; }
sum() { cksum < "$1"; }

# A table with a header and separator, eleven-style names in two spellings, a note, and a
# look-alike row in a later section that must never be touched.
fixture() {
    printf '%s\n' '---' 'title: Steps' 'status: in-progress' '---' '' '## Workflow' '' \
        '| # | Step | Status | Notes |' '|---|------|--------|-------|' \
        '| 10 | Context | — | |' '| 20 | Tech Debt | — | kept note |' '| 30 | reflection | — | |' \
        '' '## Why' '' 'Body | with a pipe.' '| 40 | Context | — | not a row of the table |' > "$F"
}

echo "-- the whole table in one call --"
fixture
out=$(printf 'context\tdone\tread the docs\ntech-debt\tskipped\tnone\n30\tdone\t\n' | S 1 --stdin); rc=$?
check "exit 0" "0" "$rc"
expect="$TMP/expect"
printf '%s\n' '---' 'title: Steps' 'status: in-progress' '---' '' '## Workflow' '' \
    '| # | Step | Status | Notes |' '|---|------|--------|-------|' \
    '| 10 | Context | done | read the docs |' '| 20 | Tech Debt | skipped | none |' '| 30 | reflection | done | |' \
    '' '## Why' '' 'Body | with a pipe.' '| 40 | Context | — | not a row of the table |' > "$expect"
check "every other byte kept" "$(sum "$expect")" "$(sum "$F")"
contains "reports each row"  "step=20 Tech Debt: — -> skipped" "$out"
check "no step left"         "current_step=" "$(printf '%s\n' "$out" | tail -1)"

echo "-- one row, note kept / given / cleared --"
fixture
out=$(S 1 20 in-progress)
check "note kept when left out" "| 20 | Tech Debt | in-progress | kept note |" "$(grep '^| 20' "$F")"
check "current step reported"   "current_step=Context" "$(printf '%s\n' "$out" | tail -1)"
S 1 'Tech Debt' done 'new note' >/dev/null
check "note replaced"           "| 20 | Tech Debt | done | new note |" "$(grep '^| 20' "$F")"
S 1 TECH_debt done '' >/dev/null
check "empty note clears it"    "| 20 | Tech Debt | done | |" "$(grep '^| 20' "$F")"
S 1 reflection - >/dev/null
check "- is read as —"          "| 30 | reflection | — | |" "$(grep '^| 30' "$F")"
check "look-alike row untouched" "| 40 | Context | — | not a row of the table |" "$(grep '^| 40' "$F")"

echo "-- notes are data --"
fixture
S 1 10 done 'a | b' >/dev/null
check "a pipe is escaped"       '| 10 | Context | done | a \| b |' "$(grep '^| 10' "$F")"
S 1 10 done 'kept \| as is' >/dev/null
check "an escaped pipe stays"   '| 10 | Context | done | kept \| as is |' "$(grep '^| 10' "$F")"
S 1 10 done "$(printf 'two\nlines')" >/dev/null
check "a line break is a space" '| 10 | Context | done | two lines |' "$(grep '^| 10' "$F")"
S 1 10 done '$(touch '"$TMP"'/pwned) "; system("touch '"$TMP"'/pwned2") "' >/dev/null
check "never executed"          "no" "$([ -e "$TMP/pwned" ] || [ -e "$TMP/pwned2" ] && echo yes || echo no)"
contains "written as given"     'system(' "$(grep '^| 10' "$F")"

echo "-- all rows or none --"
fixture; before=$(sum "$F")
err=$(S 1 nope done 2>&1); rc=$?
check "unknown step: exit 2"     "2" "$rc"
contains "unknown step named"    'no step "nope"' "$err"
S 1 context finished >/dev/null 2>&1; rc=$?
check "unknown status: exit 2"   "2" "$rc"
printf 'context\tdone\nnope\tdone\n' | S 1 --stdin >/dev/null 2>&1; rc=$?
check "one bad row: exit 2"      "2" "$rc"
check "one bad row: nothing written" "$before" "$(sum "$F")"
printf '10\tdone\ncontext\tskipped\n' | S 1 --stdin >/dev/null 2>&1; rc=$?
check "a row named twice: exit 2" "2" "$rc"
fixture
awk '{ print } /^\| 30 /{ print "| 35 | context | — | |" }' "$F" > "$F.n" && mv "$F.n" "$F"; before=$(sum "$F")
err=$(S 1 context done 2>&1); rc=$?
check "a name matching two rows: exit 2" "2" "$rc"
contains "asks for the number"   "name it by number" "$err"
check "ambiguous: nothing written" "$before" "$(sum "$F")"
S 1 35 done >/dev/null
check "by number it works"       "| 35 | context | done | |" "$(grep '^| 35' "$F")"

echo "-- the file itself --"
fixture
ino() { ls -i "$1" | awk '{ print $1 }'; }
S 1 10 done x >/dev/null; i1=$(ino "$F")
S 1 10 done x >/dev/null
check "unchanged rows: file not rewritten" "$i1" "$(ino "$F")"
printf '%s' "$(cat "$F")" > "$F.n" && mv "$F.n" "$F"
S 1 30 done >/dev/null
check "no final newline stays so" "|" "$(tail -c 1 "$F")"   # the last row's closing pipe, no newline after it
printf '%s\n' '---' 'title: Bare' 'status: proposed' '---' '' 'No table.' > "$D/TST-002.md"
S 2 context done >/dev/null 2>&1; rc=$?
check "no workflow table: exit 1" "1" "$rc"
S 9 context done >/dev/null 2>&1; rc=$?
check "unknown task: exit 1"     "1" "$rc"
S 1 >/dev/null 2>&1; rc=$?
check "missing arguments: not 0" "yes" "$([ "$rc" -ne 0 ] && echo yes || echo no)"
check "no temp file left"        "" "$(ls -A "$D" | grep '^\.set-step' || true)"

echo "-- the status the list reports (PLUG-192) --"
fixture
sed 's/^status: in-progress$/status: completed-progress/' "$F" > "$F.n" && mv "$F.n" "$F"
out=$(bash "$SC/list-tasks.sh" "$D" TST)
contains "list reports it"       '! TST-001: invalid status "completed-progress"' "$out"
out=$(bash "$SC/list-tasks.sh" "$D" TST status=proposed)
contains "whatever the filter"   '! TST-001: invalid status' "$out"
out=$(bash "$SC/list-tasks.sh" "$D" TST summary)
contains "in the summary too"    '! TST-001: invalid status' "$out"
bash "$SC/set-status.sh" "$D" TST 1 completed-progress >/dev/null 2>&1; rc=$?
check "set-status refuses it"    "1" "$rc"
bash "$SC/set-status.sh" "$D" TST 1 "approved in-progress" >/dev/null 2>&1; rc=$?
check "set-status refuses two of them" "1" "$rc"
bash "$SC/set-status.sh" "$D" TST 1 completed >/dev/null 2>&1
out=$(bash "$SC/list-tasks.sh" "$D" TST all)
lacks "a valid one is not reported" '! TST-001' "$out"

report step
