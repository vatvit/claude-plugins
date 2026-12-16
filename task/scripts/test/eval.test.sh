#!/usr/bin/env bash
# Tests for context-eval.sh (PLUG-199): recall of the context extract against a project's golden cases.
#
# Run: bash scripts/test/eval.test.sh   (from the plugin root)
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

EV="$SC/context-eval.sh"
P="$TMP/proj"; T="$P/.tasks"; mkdir -p "$T"
ev() { bash "$EV" "$T" TST "$@" 2>&1; }
task() { # task <num> <title> [related]   (stdin: body)
    { printf -- '---\ntitle: "%s"\nstatus: proposed\n' "$2"
      [ -n "${3:-}" ] && printf 'related: [%s]\n' "$3"
      printf -- '---\n\n'; cat; } > "$T/TST-$1.md"
}
task 001 "Export invoices to the ledger" "TST-003" </dev/null
task 002 "Invoice numbering" <<'X'
The user said: invoices must export nightly, never on demand.
X
task 003 "Ledger backup" <<'X'
The user said: keep the backup offsite, always.
X
task 004 "Unrelated chores" <<'X'
The user said: rotate the night shift weekly.
X

C="$TMP/cases.tsv"
printf '# golden cases\n\nTST-001\texport nightly, never on demand\tby words\nTST-001\tbackup offsite\trelated\nTST-001\trotate the night shift\tnot linked\n' > "$C"
# a CRLF case file and a fourth column with --words for the case
printf 'TST-001\trotate the night shift\t\tshift weekly\r\n' > "$TMP/words.tsv"

out="$(ev "$C")"; rc=$?
echo "== a run =="
check "E1 exit 0 whatever the recall" "0" "$rc"
contains "E2 a header names the columns" "$(printf 'case\tid\tresult\tsection\tat\tbytes\tnote')" "$out"
contains "E3 a case found by words names the section" "$(printf '1\tTST-001\tfound\twords\t')" "$out"
contains "E4 a linked case names the link" "$(printf '2\tTST-001\tfound\tlinked (related)\t')" "$out"
contains "E5 a missed case says so, with its note" "$(printf '3\tTST-001\tMISSED\t-\t')" "$out"
contains "E3b the row's file:line is named, to tell a copy from the original" "$(printf '1\tTST-001\tfound\twords\t.tasks/TST-002.md:6\t')" "$out"
contains "E3c a linked row too" "$(printf '\tlinked (related)\t.tasks/TST-003.md:6\t')" "$out"
contains "E5b the note is kept" "not linked" "$out"
check "E6 the bytes are the extract's own size" \
  "$(bash "$SC/context-gather.sh" "$T" TST TST-001 | wc -c | tr -d ' ')" \
  "$(printf '%s\n' "$out" | awk -F'\t' '$1 == "1" { print $6 }')"
contains "E7 the tally" "found 2 of 3" "$out"
lacks "E7b the phrase itself is never echoed" "backup offsite" "$out"

echo "== per-case words, options passed on =="
out="$(ev "$TMP/words.tsv")"
contains "E8 a fourth column is the case's --words; CRLF is read" "$(printf '1\tTST-001\tfound\twords\t')" "$out"
out="$(ev "$C" --max 0)"
contains "E9 context-gather options pass through" "found 0 of 3" "$out"
out="$(ev "$C" --nope)"; rc=$?
check "E9b a bad context-gather option is an error case, not a crash" "0" "$rc"
contains "E9c the error is shown" "$(printf '1\tTST-001\terror\t')" "$out"

echo "== baseline =="
ev "$C" > "$TMP/base.out"
printf 'TST-001\texport nightly, never on demand\tby words\nTST-001\tnot in any task\nTST-001\trotate the night shift\t\tshift weekly\n' > "$TMP/c2.tsv"
out="$(ev "$TMP/c2.tsv" --baseline "$TMP/base.out")"
contains "E10 a case lost against the baseline is named" "lost 1: 2 TST-001" "$out"
contains "E10b a case gained is named" "gained 1: 3 TST-001" "$out"
out="$(ev "$C" --baseline "$TMP/base.out")"
contains "E10c the same run loses nothing" "lost 0, gained 0" "$out"

echo "== pointers (PLUG-201) =="
task 005 "Ledger rules" <<'X'
Follows TST-001.
The user said: first old ruling.

The user said: the oldest ruling is about
  wooden oaks and their care.

The user said: third ruling.

The user said: fourth ruling.

The user said: fifth ruling.
X
printf 'TST-001\twooden oaks\tolder quote\nTST-001\tfifth ruling\nTST-001\tnowhere at all\n' > "$TMP/p.tsv"
out="$(ev "$TMP/p.tsv")"
contains "E15 a quote reached only by a pointer is pointed, with its file:line" "$(printf '1\tTST-001\tpointed\tpointer (mentions TST-001)\t')" "$out"
contains "E15b the pointed row names where the phrase is" "$(printf '\t.tasks/TST-005.md:9\t')" "$out"
contains "E15d a quote shown is still found" "$(printf '2\tTST-001\tfound\tlinked (mentions TST-001)\t')" "$out"
contains "E15c the tally counts pointed apart" "found 1 of 3; pointed 1" "$out"
task 006 "Own rulings" <<'X'
The user said: the own ruling is
wrapped on two lines.
X
printf 'TST-006\town ruling is wrapped\tin its own file\nTST-006\tnowhere at all\n' > "$TMP/o.tsv"
out="$(ev "$TMP/o.tsv")"
contains "E16 a quote only in the task's own file is own, not missed, with its line" "$(printf '1\tTST-006\town\town\t.tasks/TST-006.md:6\t')" "$out"
contains "E16b a quote nowhere is still missed" "$(printf '2\tTST-006\tMISSED\t')" "$out"
contains "E16c the tally counts own apart" "found 0 of 2; own 1" "$out"
printf '6\town ruling is wrapped\nTST-6\town ruling is wrapped\n' > "$TMP/o2.tsv"
out="$(ev "$TMP/o2.tsv")"
contains "E16d a case id written as a number is the same task (PLUG-207)" "$(printf '1\t6\town\town\t.tasks/TST-006.md:6\t')" "$out"
contains "E16e and without its zeros" "$(printf '2\tTST-6\town\town\t.tasks/TST-006.md:6\t')" "$out"
printf 'case\tid\tresult\tsection\tat\tbytes\tnote\n1\tTST-001\tfound\tx\t-\t1\t\n2\tTST-001\tfound\tx\t-\t1\t\n3\tTST-001\tpointed\tx\t-\t1\t\n' > "$TMP/pb.out"
out="$(ev "$TMP/p.tsv" --baseline "$TMP/pb.out")"
contains "E17 found then pointed, and pointed then missed, are both lost" "lost 2: 1 TST-001 3 TST-001" "$out"
printf 'case\tid\tresult\tsection\tat\tbytes\tnote\n1\tTST-001\tMISSED\tx\t-\t1\t\n2\tTST-001\tfound\tx\t-\t1\t\n3\tTST-001\tMISSED\tx\t-\t1\t\n' > "$TMP/pc.out"
contains "E17b missed then pointed is gained" "lost 0; gained 1: 1 TST-001" "$(ev "$TMP/p.tsv" --baseline "$TMP/pc.out")"
mkdir -p "$P/docs"; printf 'Notes for TST-001.\nThe user said: copper kettles stay.\n' > "$P/docs/n.md"
printf 'TST-001\tcopper kettles\tin a doc naming it\n' > "$TMP/d.tsv"
contains "E18 a phrase in the second part of a pointer row is pointed, with that part's label" "$(printf '1\tTST-001\tpointed\tpointer (in a doc naming TST-001)\tdocs/n.md:2\t')" "$(ev "$TMP/d.tsv")"
rm -rf "$P/docs"
echo "== bad input =="
for bad in "only-an-id" "$(printf 'TST-001\t')" ; do
    printf '%s\n' "$bad" > "$TMP/bad.tsv"
    ev "$TMP/bad.tsv" >/dev/null; check "E11 a case without a phrase: exit 2 ($bad)" "2" "$?"
done
printf '# nothing\n' > "$TMP/empty.tsv"; ev "$TMP/empty.tsv" >/dev/null; check "E11b no cases: exit 2" "2" "$?"
ev "$TMP/missing.tsv" >/dev/null; check "E11c no case file: exit 2" "2" "$?"
ev "$C" --baseline "$TMP/missing" >/dev/null; check "E11d no baseline file: exit 2" "2" "$?"
printf 'TST-001\t$(touch %s/pwned)\n' "$TMP" > "$TMP/inj.tsv"; ev "$TMP/inj.tsv" >/dev/null
check "E12 a phrase is data, never run" "no" "$([ -e "$TMP/pwned" ] && echo yes || echo no)"

echo "== read-only =="
before="$(cd "$P" && ls -lR | cksum)"; ev "$C" >/dev/null
check "E13 the register is not touched" "$before" "$(cd "$P" && ls -lR | cksum)"

mkdir -p "$TMP/td"; TMPDIR="$TMP/td" bash "$EV" "$T" TST "$C" >/dev/null 2>&1
check "E14 no temp file is left behind" "0" "$(ls -A "$TMP/td" | wc -l | tr -d ' ')"

report eval
