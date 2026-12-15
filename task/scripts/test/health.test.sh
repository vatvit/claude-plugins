#!/usr/bin/env bash
# Tests for epic-dashboard.sh --mode health (PLUG-189): the register health leads of an epic.
#
# health is a mode of the dashboard, not a second script: the same epic resolver and the same
# member read, plus leads Claude then judges one by one (STALE, WAITS ON USER, WAITS ON
# EXTERNAL, MAYBE DONE, MAYBE DUPLICATE). The default mode stays byte-identical (H1).
#
# Run: bash scripts/test/health.test.sh   (from the plugin root)
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

SCRIPT="$SC/epic-dashboard.sh"
P="$TMP/proj"; T="$P/.tasks"; mkdir -p "$T"
DAY=86400; NOW=1765000000                       # a fixed clock: TASK_NOW
at() { echo "@$((NOW - $1 * DAY)) +0000"; }   # at <days ago> -> a git date

json() { TASK_NOW=$NOW bash "$SCRIPT" "$T" TST "$@" 2>/dev/null; }
health() { json alpha --mode health | sed 's/.*"health"://'; }
# lead <kind> -> the ids reported for that kind, space separated
lead() { health | grep -oE "\"$1\":\[[^]]*\]" | grep -oE '"TST-[0-9]+"' | tr -d '"' | tr '\n' ' ' | sed 's/ $//'; }

task() { # task <num> <status> <title>   (stdin: body)
    { printf -- '---\ntitle: "%s"\nstatus: %s\ntype: feature\nepic: alpha\npriority: medium\n---\n\n' "$3" "$2"; cat; } > "$T/TST-$1.md"
}
commit() { # commit <days ago> <message> [path...]
    local d; d="$(at "$1")"; local m="$2"; shift 2
    git -C "$P" add -A -- "${@:-.}" >/dev/null
    GIT_AUTHOR_DATE="$d" GIT_COMMITTER_DATE="$d" git -C "$P" commit -q --allow-empty -m "$m"
}

git -C "$P" init -q; git -C "$P" config user.email t@t; git -C "$P" config user.name t
printf -- '---\ntitle: "E"\nstatus: in-progress\ntype: epic\nepic-name: alpha\n---\n\n## Goal\n\ng\n' > "$T/TST-001.md"
task 002 in-progress "Old work nobody touched" </dev/null
task 003 in-progress "Fresh work" </dev/null
task 004 proposed "Pick a colour" <<'X'
## Notes

Needs a decision: an older question.
Some text.
Waits on the user: which colour, red or blue?
X
task 005 approved "Ship the importer" <<'X'
Blocked until JIRA-42 is merged by the other team.
See also TST-002, which is ours.
X
task 006 in-progress "Build the export" </dev/null
task 007 proposed "Export the report as CSV file" </dev/null
task 008 proposed "Export report as a CSV file" </dev/null
task 009 completed "Old and done" <<'X'
Waits on the user: an old question.
X
Y=""; i=0; while [ $i -lt 150 ]; do Y="${Y}я"; i=$((i+1)); done
task 010 proposed "Long question" <<X
Waits on the user: $Y
X
# loose tasks, in no epic: the backlog form (PLUG-193)
printf -- '---\ntitle: "Loose and done"\nstatus: proposed\ntype: bug\ntags: ["x"]\n---\n\nbody\n' > "$T/TST-011.md"
printf -- '---\ntitle: "Loose and stale"\nstatus: in-progress\ntype: bug\ntags: ["y", "x-tra"]\n---\n\nbody\n' > "$T/TST-012.md"
commit 30 "tasks: all"
commit 10 "fix: the loose one (TST-011)"
commit 20 "feat: export (TST-006)"
touch "$T/TST-003.md"; printf 'more\n' >> "$T/TST-003.md"; commit 1 "tasks: TST-003 progress" "$T/TST-003.md"

echo "== modes =="
check "H1 default output equals --mode status" "$(json alpha)" "$(json alpha --mode status)"
lacks "H1b status mode has no health" '"health"' "$(json alpha)"
contains "H1c health mode keeps the status fields" '"queue":[' "$(json alpha --mode health)"
json alpha --mode nope >/dev/null; check "H1d an unknown mode is an error" "2" "$?"
json alpha --stale-days x >/dev/null; check "H1e a non-numeric day count is an error" "2" "$?"
json alpha --bogus >/dev/null; check "H1f an unknown option is an error" "2" "$?"

echo "== leads =="
check "H2 stale: in-progress, unchanged in git for 7 days or more" "TST-002 TST-006" "$(lead stale)"
contains "H2b the age in days is given" '"id":"TST-002","days":30' "$(health)"
check "H2c --stale-days moves the bar" "" "$(json alpha --mode health --stale-days 40 | grep -oE '"stale":\[[^]]*\]' | grep -oE 'TST-[0-9]+')"
check "H3 waits on the user: a marker line in an open task" "TST-004 TST-010" "$(lead waits_user)"
contains "H3b the line itself is quoted" 'Waits on the user: which colour, red or blue?' "$(health)"
lacks "H3e the newest marker line wins, not the first" 'an older question' "$(health)"
contains "H3c with the days since the task last changed" '"id":"TST-004","days":30' "$(health)"
check "H3d --user-marker replaces the defaults" "TST-005" \
  "$(json alpha --mode health --user-marker 'merged by the other' | grep -oE '"waits_user":\[[^]]*\]' | grep -oE 'TST-[0-9]+' | tr '\n' ' ' | sed 's/ $//')"
check "H4 waits on another team: a foreign id beside a wait word" "TST-005" "$(lead waits_external)"
contains "H4b names the foreign id" '"ref":"JIRA-42"' "$(health)"
lacks "H4c our own ids are not foreign" '"ref":"TST-002"' "$(health)"
json alpha --mode health --external '([' >/dev/null; check "H4d a broken --external pattern is an error" "2" "$?"
check "H5 maybe done: a commit names the id after the task last changed" "TST-006" "$(lead maybe_done)"
contains "H5b names the commit" '"id":"TST-006","commit":"' "$(health)"
check "H6 maybe duplicate: near-identical titles" "TST-007 TST-008" "$(lead maybe_duplicate)"
lacks "H7 a closed task gives no lead" 'TST-009' "$(health)"

Y90=""; i=0; while [ $i -lt 90 ]; do Y90="${Y90}я"; i=$((i+1)); done
contains "H3f a long line is cut whole characters, with an ellipsis" "\"line\":\"Waits on the user: ${Y90}…\"" "$(health)"

echo "== the whole backlog (PLUG-193) =="
bl() { TASK_NOW=$NOW bash "$SCRIPT" "$T" TST --backlog "$@" 2>/dev/null; }
bllead() { bl "$@" | grep -oE "\"$LEAD\":\[[^]]*\]" | grep -oE '"TST-[0-9]+"' | tr -d '"' | tr '\n' ' ' | sed 's/ $//'; }
out="$(bl)"; rc=$?
check "H9 --backlog exits 0" "0" "$rc"
contains "H9b says its scope and how many open tasks it read (epics not counted: their members are)" '"scope":"backlog","open":10' "$out"
lacks "H9c no epic fields" '"subtasks"' "$out"
LEAD=maybe_done; check "H9d a loose task named by a later commit is maybe done; an epic member still is" "TST-006 TST-011" "$(bllead)"
LEAD=stale; check "H9e stale covers loose tasks too" "TST-002 TST-006 TST-012" "$(bllead)"
lacks "H9f a closed task gives no lead" 'TST-009' "$out"
LEAD=maybe_done; check "H9g --tag narrows to the open tasks with that tag" "TST-011" "$(bllead --tag x)"
contains "H9h with the tag in the scope" '"scope":"backlog","tag":"x","open":1' "$(bl --tag x)"
LEAD=stale; check "H9i a tag matches whole, not as a prefix" "" "$(bllead --tag x)"
contains "H9j health options apply" '"stale_days":40' "$(bl --stale-days 40)"
TASK_NOW=$NOW bash "$SCRIPT" "$T" TST alpha --tag x >/dev/null 2>&1; check "H9k --tag without --backlog is an error" "2" "$?"
TASK_NOW=$NOW bash "$SCRIPT" "$T" TST --backlog --mode status >/dev/null 2>&1; check "H9l the backlog form is health only" "2" "$?"
check "H9m the epic form is unchanged by loose tasks" "TST-006" "$(lead maybe_done)"

echo "== outside git =="
Q="$TMP/plain"; mkdir -p "$Q"; cp "$T"/*.md "$Q/"
out="$(TASK_NOW=$NOW bash "$SCRIPT" "$Q" TST alpha --mode health 2>/dev/null)"; rc=$?
check "H8 works outside git" "0" "$rc"
contains "H8b maybe done is empty without history" '"maybe_done":[]' "$out"

report health
