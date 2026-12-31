#!/usr/bin/env bash
# The SessionStart hook: the session file crew reads, and the warning about a lost role.
. "$(dirname "$0")/helpers.sh"

E="$TMP/empty"; new_repo "$E"
check "1a no .roles: silent" "" "$(hook "$E" s0 anything)"
check "1b and writes nothing" no "$([ -e "$E/.git/role" ] && echo yes || echo no)"

R="$TMP/re po"; new_repo "$R"; role "$R" new alpha >/dev/null; role "$R" new beta >/dev/null
fill "$R" alpha 'Alpha "A"' "Looks: colour, type" "Style \\ tone"
D="$R/.git/role/sessions"
check "2a a session with no role: silent" "" "$(hook "$R" s1)"
check "2b and unrecorded" no "$([ -e "$D/s1" ] && echo yes || echo no)"
check "2c an unknown role in the environment is no role" "" "$(hook "$R" s1 stranger; cat "$D/s1" 2>/dev/null)"

check "3a a started role: silent" "" "$(hook "$R" s2 alpha)"
check "3b recorded for crew" 'role=alpha
title=Alpha "A"
zone=Looks: colour, type
decides=Style \ tone' "$(sed '/^since=/d' "$D/s2")"
has "3c with a time" "since=" "$(cat "$D/s2")"
sed 's/^since=.*/since=5/' "$D/s2" > "$TMP/x"; cp "$TMP/x" "$D/s2"
fill "$R" alpha Alpha "New zone" ""
hook "$R" s2 alpha compact >/dev/null
has "3d refreshed at every start" "zone=New zone" "$(cat "$D/s2")"
has "3e since is kept" "since=5" "$(cat "$D/s2")"
mkdir -p "$R/sub"; hook "$R/sub" s3 alpha >/dev/null
check "3f from a sub-folder" yes "$([ -e "$D/s3" ] && echo yes || echo no)"

out="$(hook "$R" s2 "" resume)"
has "4a role lost: the user is told" '"systemMessage":"' "$out"
has "4b Claude is told" '"additionalContext":"' "$out"
has "4c with the command" "bash .roles/start.sh alpha --resume s2" "$out"
check "4d one line of JSON" 1 "$(printf '%s\n' "$out" | grep -c .)"
check "4e a neighbour hears nothing" "" "$(hook "$R" s9 "" resume)"
out="$(hook "$R" s2 beta resume)"
has "4f another role: told of the mix" "alpha" "$out"
has "4g and recorded as the new one" "role=beta" "$(cat "$D/s2")"

touch -t 202001010000 "$D/s3"; hook "$R" s4 alpha >/dev/null
check "5a an old session file is pruned" no "$([ -e "$D/s3" ] && echo yes || echo no)"
hook "$R" "../evil" alpha >/dev/null; check "5b an unsafe id writes nothing" no "$([ -e "$R/.git/role/evil" ] && echo yes || echo no)"
hook "$R" ".." alpha >/dev/null; check "5c nor does .." 0 $?

git -C "$R" add -A; git -C "$R" commit -qm init; git -C "$R" worktree add -q "$TMP/wt" -b wt   # fixture only
hook "$TMP/wt" s5 alpha >/dev/null
check "6a a worktree shares the state" yes "$([ -e "$D/s5" ] && echo yes || echo no)"
N="$TMP/nogit"; mkdir -p "$N"; role "$N" new dba >/dev/null; hook "$N" s6 dba >/dev/null
check "6b outside git: .role/ in the project" yes "$([ -e "$N/.role/sessions/s6" ] && echo yes || echo no)"
if [ "$(id -u)" != 0 ]; then   # root ignores the mode
    chmod 500 "$D"; hook "$R" s7 alpha >/dev/null; check "6c unwritable state: still exit 0" 0 $?
    has "6d and says so" "role:" "$(cat "$TMP/hook.err")"; chmod 700 "$D"
fi
HOME="$TMP/none" hook "$R" s8 alpha >/dev/null; check "7 without HOME" yes "$([ -e "$D/s8" ] && echo yes || echo no)"
finish
