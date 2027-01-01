#!/usr/bin/env bash
# PLUG-222: the watchdog in a crew with leads — waiting for a member is not silence, a real stall still is, and leads
# never cost the coordinator a wake more than the same crew without them.
. "$(dirname "$0")/helpers.sh"
R="$TMP/repo"; new_repo "$R"
join "$R" s1 coordinator; join "$R" s2
ST="$R/.git/crew"
. "$(dirname "$0")/clock.sh"
echo "-- leads: waiting for a member is not silence (PLUG-222)"
join "$R" la; join "$R" lb; join "$R" a1; join "$R" b1
team() { crew_as a1 "$R" lead la; crew_as b1 "$R" lead lb; }
noteam() { crew_as a1 "$R" lead --clear; crew_as b1 "$R" lead --clear; }
quiet() { for n in s1 s2 la lb a1 b1; do seen $n "${1:-0}"; done; }
reset() { rm -rf "$ST/mail" "$ST/unread" "$ST/watch.beat" "$ST/watch.reported"; quiet 0; }
ask() { CREW_NOW="$(at "$1")" crew_as "$2" "$R" msg "$3" --to "$4" --send x; }      # ask <minute> <from> <ask|status> <to>
readit() { crew_as "$1" "$R" inbox; }
silent() { W "$1" | sed -n 's/^\([a-z0-9]*\) silent.*/\1/p' | sort | paste -sd' ' -; }        # silent <minute> -> who is reported
{ team; crew_as la "$R" task A; crew_as lb "$R" task B
  for x in "a1 A1" "b1 B1"; do crew_as s1 "$R" task --clear --for "${x% *}"; crew_as "l${x:0:1}" "$R" task "${x#* }" --for "${x% *}"; done; } >/dev/null 2>&1
reset; seen a1 20; seen b1 20
check "a lead whose people work" "" "$(silent 30)"
reset; seen b1 20
check "a stalled team: the worker is named, not its lead" a1 "$(silent 30)"
reset; seen la 20; seen b1 20; ask 1 a1 ask la >/dev/null 2>&1; readit la >/dev/null
check "a worker waits for the answer of an active lead" "" "$(silent 30)"
ask 3 la status a1 >/dev/null 2>&1; readit a1 >/dev/null; seen a1 4; seen la 50; seen b1 50
check "answered: its next silence counts" a1 "$(silent 50)"
reset; seen b1 20; ask 1 a1 ask la >/dev/null 2>&1; readit la >/dev/null
check "the lead is silent too: only the lead" la "$(silent 30)"
reset; seen la 30; seen b1 30; ask 1 a1 ask la >/dev/null 2>&1; readit la >/dev/null; seen a1 10
check "it worked on after asking, then stalled" a1 "$(silent 30)"
reset; seen b1 20; ask 1 a1 ask s1 >/dev/null 2>&1; readit s1 >/dev/null
check "waiting for the coordinator" "" "$(silent 30)"
reset; seen b1 30; seen la 30; ask 1 a1 ask s2 >/dev/null 2>&1; readit s2 >/dev/null
check "asked one who is silent and owns nothing: still reported" a1 "$(silent 30)"
reset; ask 1 a1 ask s2 >/dev/null 2>&1; ask 1 s2 ask b1 >/dev/null 2>&1; ask 1 b1 ask a1 >/dev/null 2>&1
for n in a1 s2 b1; do readit $n >/dev/null; done; seen la 30; seen lb 30
check "a circle of silent members hides nobody" "a1 b1" "$(silent 30)"

echo "-- leads cost no wake (PLUG-222)"
# two hours on the fake clock, the same events: la and lb wait for their people, who work and then go quiet
event() { for n in a1 b1; do [ "$1" -gt 40 ] || seen $n "$1"; done; }
wakes() { # wakes -> how often a coordinator that restarts its watch is woken in 2 hours
    local m=0 k=0 out
    while [ "$m" -lt 120 ]; do
        out="$(STEP=10 night "$m" 120 --max 20)"; m="$(echo "$out" | sed -n 's/^exit=.* at=//p')"
        case "$out" in *exit=9*) break ;; esac
        k=$((k + 1)); m=$((m + 1))
    done
    echo "$k"
}
reset; with="$(wakes)"
noteam >/dev/null; reset; without="$(wakes)"
check "no more wakes with leads than without ($with, $without)" yes "$([ "$with" -le "$without" ] && [ "$with" -gt 0 ] && echo yes || echo no)"
event() { :; }
reset; for n in a1 b1 la lb; do crew_as s1 "$R" task --clear --for $n; done >/dev/null 2>&1
STEP=20 night 0 60 --max 20 >/dev/null; team >/dev/null
check "changing a lead is no change of state" "exit=9 at=121" "$(STEP=20 night 61 121 --max 20)"
finish
