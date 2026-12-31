#!/usr/bin/env bash
# PLUG-221: members' roles, read from the role plugin's session files. The files are fixtures here: crew
# needs only their format, <git common dir>/role/sessions/<session id>, never the plugin.
. "$(dirname "$0")/helpers.sh"
R="$TMP/repo"; new_repo "$R"; D="$R/.git/role/sessions"
as_role() { mkdir -p "$D"; printf 'role=%s\ntitle=%s\nzone=%s\ndecides=%s\nsince=1\n' "$2" "T $2" "$3" "$4" > "$D/$1"; }   # <sid> <role> <zone> <decides>
start_hook() { hook session-start.sh "$(payload "$1" "$R" x x x)"; }
join "$R" "Max" coordinator; join "$R" w2; join "$R" w3

echo "-- no roles: nothing new"
out="$(crew_as Max "$R" status)"
check "the members line is as before" yes "$(contains "sessions: Max coordinator · w2 worker · w3 worker
" "$out
")"
check "…no roles part" no "$(contains "roles:" "$out")"
check "…a message head is as before" "[repo] w2 → Max: STATUS" "$(crew_as w2 "$R" msg status hi | head -1)"

echo "-- roles beside positions"
as_role sid-w2 art-director "how it looks" "visual style"
as_role sid-w3 reviewer "code quality" ""
as_role sid-stranger dba "data" "schema"
crew_as w2 "$R" task T-12 >/dev/null
out="$(crew_as Max "$R" status)"
check "status: position, role, task" yes "$(contains "w2 worker (art-director) on T-12 · w3 worker (reviewer)" "$out")"
check "…the coordinator sees zone and decides" yes "$(contains "  w2 (art-director): how it looks · decides: visual style" "$out")"
check "…no decides: advises" yes "$(contains "  w3 (reviewer): code quality · advises only" "$out")"
check "…a session outside the crew is not listed" no "$(contains dba "$out")"
out="$(crew_as w2 "$R" status)"
check "a worker sees the roles" yes "$(contains "w3 worker (reviewer)" "$out")"
check "…not the zones" no "$(contains "code quality" "$out")"
check "whoami shows them" yes "$(contains "w2 worker (art-director)" "$(cd "$R" && bash "$C" whoami)")"
check "active shows them" yes "$(contains "w2 worker (art-director)" "$(cd "$R" && bash "$C" active)")"
check "SessionStart shows them" yes "$(contains "w2 worker (art-director)" "$(start_hook sid-Max)")"
check "the coordinator is still found" yes "$(contains "(Max coordinates)" "$(start_hook sid-w2)")"

echo "-- the sender's role in every message"
check "msg" "[repo] w2 (art-director) → Max: STATUS" "$(crew_as w2 "$R" msg status hi | head -1)"
check "to a member with a role: the address stays a plain name" "[repo] w3 (reviewer) → w2: STATUS" "$(crew_as w3 "$R" msg status --to w2 hi | head -1)"
crew_as w3 "$R" task T-12 --take >/dev/null 2>&1
check "task take-over mail" yes "$(contains "w3 (reviewer) → w2: TASK" "$(crew_as w2 "$R" inbox)")"
check "no other head built by hand" "" "$(cat "$S"/*.sh "$S"/*.d/*.sh | grep -E 'display_of "[^"]*"\) →' || true)"

echo "-- the role follows the session"
(cd "$R" && bash "$C" whoami w2 --sid sid-new --take) >/dev/null 2>&1
check "a new session under the name has no role" yes "$(contains "w2 worker · " "$(crew_as Max "$R" status)")"
as_role sid-new dba "data" ""
check "…until it is recorded" yes "$(contains "w2 worker (dba)" "$(crew_as Max "$R" status)")"

echo "-- a broken role file"
printf 'role=../x y\nzone=z\n' > "$D/sid-new"
out="$(crew_as Max "$R" status)"; check "an invalid name: no role" yes "$(contains "w2 worker · " "$out")"
: > "$D/sid-new"; out="$(crew_as Max "$R" status)"; check "an empty file: status still works" 0 $?
printf 'role=dba\n' > "$D/sid-new"
check "no zone: said so" yes "$(contains "  w2 (dba): no zone given · advises only" "$(crew_as Max "$R" status)")"

echo "-- from a linked worktree"
git -C "$R" worktree add -q "$TMP/wt" -b wt    # a fixture repo, removed with TMP
check "the same roles" yes "$(contains "w3 worker (reviewer)" "$(crew_as Max "$TMP/wt" status)")"

echo "-- the end-of-crew message"
as_role sid-Max lead "all" ""
check "names the role too" yes "$(contains "Max (lead) → all: CREW ENDED" "$(crew_as Max "$R" end --force)")"
finish
