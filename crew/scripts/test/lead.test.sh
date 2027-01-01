#!/usr/bin/env bash
# PLUG-222: leads and their teams — setting a lead and its limits, who assigns, where messages go, what each member
# is shown, a lead that leaves, and a crew without leads, which is as before.
. "$(dirname "$0")/helpers.sh"
R="$TMP/repo"; new_repo "$R"; ST="$R/.git/crew"
for n in w1 w2 w3 w4 be art; do join "$R" $n; done; join "$R" Max coordinator
as() { crew_as "$@" 2>&1; }                                     # as <name> <repo> <command…>, stderr too
lead() { sed -n 's/^lead=//p' "$ST/sessions/$1"; }

echo "-- no leads: nothing new"
check "status has no teams" no "$(contains "teams:" "$(as Max "$R" status)")"
check "…and no lead line" no "$(contains "your lead" "$(as w1 "$R" status)")"
check "a message goes to the coordinator" "[repo] w1 → Max: STATUS" "$(as w1 "$R" msg status hi | head -1)"
check "the coordinator assigns to anyone" "task: T-1 — w1's" "$(as Max "$R" task T-1 --for w1)"
check "a worker does not" yes "$(contains "only the coordinator assigns" "$(as w1 "$R" task T-9 --for w2)")"
as Max "$R" task --clear --for w1 >/dev/null

echo "-- setting a lead"
check "by itself" "lead: w1 answers to art" "$(as w1 "$R" lead art)"
check "by the coordinator" "lead: w3 answers to be" "$(as Max "$R" lead be --for w3)"
check "not by another member" yes "$(contains "only the coordinator sets another" "$(as w1 "$R" lead be --for w2)")"
check "…nothing written" "" "$(lead w2)"
check "a worker-lead under the coordinator" "lead: art answers to Max" "$(as art "$R" lead Max)"
as w4 "$R" lead be >/dev/null
check "the tree" "Max · coordinator
  art
    w1
  w2
be
  w3
  w4" "$(as w2 "$R" lead)"

echo "-- refused"
refused() { contains "$1" "$2"; }
check "unknown" yes "$(refused "no session 'nobody'" "$(as w2 "$R" lead nobody)")"
check "itself" yes "$(refused "cannot lead itself" "$(as w2 "$R" lead w2)")"
check "a circle" yes "$(refused "cannot lead each other" "$(as art "$R" lead w1)")"
check "the coordinator has no lead" yes "$(refused "it answers to the user" "$(as Max "$R" lead be)")"
check "under a worker-lead's worker" yes "$(refused "worker of a worker-lead" "$(as w2 "$R" lead w1)")"
check "a lead with people under a led member" yes "$(refused "be has people and art has a lead" "$(as be "$R" lead art)")"
as w2 "$R" lead w3 >/dev/null     # be → w3 → w2
check "the lead of a worker-lead under another lead" yes "$(refused "be leads w3, who has people too" "$(as be "$R" lead Max)")"
check "…none was written" ":Max:" "$(lead be):$(lead art):$(lead Max)"
as w2 "$R" lead --clear >/dev/null
check "cleared" "" "$(lead w2)"

echo "-- who assigns"
check "a lead to its people" "task: T-1 — w1's" "$(as art "$R" task T-1 --for w1)"
check "not to another team's: its lead is named" yes "$(contains "w3 is in the team of be" "$(as art "$R" task T-2 --for w3)")"
check "the coordinator neither" yes "$(contains "w3 is in the team of be" "$(as Max "$R" task T-2 --for w3)")"
check "…nor to another top lead" yes "$(contains "come from the user" "$(as Max "$R" task T-2 --for be)")"
check "…nor past a worker-lead" yes "$(contains "w1 is in the team of art" "$(as Max "$R" task T-2 --for w1 --take)")"
check "…but to its worker-lead and to a member with no lead" "task: T-3 — art's|task: T-4 — w2's" "$(as Max "$R" task T-3 --for art)|$(as Max "$R" task T-4 --for w2)"
check "another lead may not clear" yes "$(contains "in the team of art" "$(as be "$R" task --clear --for w1)")"
check "the coordinator may clear any" "task: none for w1" "$(as Max "$R" task --clear --for w1)"

echo "-- where messages go"
to() { as "$@" | head -1 | sed 's/.* → \([^:]*\):.*/\1/'; }      # to <name> <repo> msg … -> the recipient
check "status, decision, ask, handoff: the lead" "art art art art" "$(to w1 "$R" msg status x) $(to w1 "$R" msg decision x) $(to w1 "$R" msg ask x) $(to w1 "$R" msg handoff)"
check "a worker-lead's: its lead" Max "$(to art "$R" msg status x)"
check "another top lead's: the coordinator" Max "$(to be "$R" msg handoff)"
echo x > "$R/f.txt"; as w3 "$R" hold f.txt >/dev/null
check "holds: the coordinator" Max "$(to w3 "$R" msg hold f.txt)"
check "--to wins" w2 "$(to w1 "$R" msg status --to w2 x)"
edit "$R" w3 b.txt changed
out="$(as be "$R" msg handoff --for w3 --task T-7)"
check "accepted work goes to the coordinator" yes "$(contains "be → Max: HANDOFF — T-7" "$out")"
check "…with the member's paths and holds" yes:yes:yes "$(contains "work of w3, accepted by me" "$out"):$(contains "  b.txt" "$out"):$(contains "holds w3 releases" "$out")"
check "only one's own people's" yes "$(contains "not one of your people" "$(as art "$R" msg handoff --for w3)")"
check "a worker-lead's goes straight to the coordinator too" Max "$(to art "$R" msg handoff --for w1)"
check "a decision by a lead" yes "$(contains "the lead's (art)" "$(as art "$R" msg decision x --by lead)")"
as w1 "$R" msg ask "which colour?" --send >/dev/null
check "a question arrives" yes "$(contains "which colour?" "$(as art "$R" inbox)")"

echo "-- what each member sees"
check "status: the tree" yes "$(contains "teams:
  Max · coordinator
    art on T-3
      w1
    w2 on T-4
  be" "$(as w2 "$R" status)")"
check "a worker: its lead" yes "$(contains "you: your lead: art" "$(as w1 "$R" status)")"
check "a worker-lead: both" yes "$(contains "you: your lead: Max · your people: w1" "$(as art "$R" status)")"
check "a top lead: the user" yes "$(contains "your lead: the user · your people: w3, w4" "$(hook session-start.sh "$(payload sid-be "$R" x x x)")")"
D="$R/.git/role/sessions"; mkdir -p "$D"; printf 'role=dba\nzone=the data\ndecides=the schema\n' > "$D/sid-w3"
check "a lead sees zones and decides" yes "$(contains "w3 (dba): the data · decides: the schema" "$(as be "$R" status)")"
check "a worker does not" no "$(contains "the schema" "$(as w1 "$R" status)")"

echo "-- joining again, renaming, a new coordinator"
who() { (cd "$R" && bash "$C" whoami "$@") >/dev/null 2>&1; }
who w1 --sid sid-w1b --take
check "a re-join keeps the lead" art "$(lead w1)"
who w1x --sid sid-w1b
check "a renamed member keeps it" art "$(lead w1x)"
who painter --sid sid-art
check "a renamed lead keeps its people and its lead" "painter Max" "$(lead w1x) $(lead painter)"
who painter coordinator --sid sid-art --take
check "a new coordinator has no lead" "" "$(lead painter)"
who Max coordinator --sid sid-Max --take
as painter "$R" lead Max >/dev/null

echo "-- a lead leaves"
who --leave painter
check "its people go to its lead" Max "$(lead w1x)"
check "…and are told" yes "$(contains "painter left the crew. You now answer to Max" "$(as w1x "$R" inbox)")"
who --leave be
check "without one: to the coordinator" ":" "$(lead w3):$(lead w4)"
check "…and are told" yes "$(contains "You now answer to Max" "$(as w3 "$R" inbox)")"
check "the coordinator assigns to them" "task: T-8 — w3's" "$(as Max "$R" task T-8 --for w3)"
sed 's/^lead=.*/lead=ghost/' "$ST/sessions/w1x" > "$TMP/x" && cp "$TMP/x" "$ST/sessions/w1x"
check "a lead whose session is gone: the coordinator" Max "$(to w1x "$R" msg status x)"
finish
