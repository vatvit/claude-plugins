#!/usr/bin/env bash
# A fake clock for the watchdog suites. Sourced after the crew exists: needs $R (the repo, coordinator s1) and $ST (its state).
T0="$(date +%s)"
at() { echo $((T0 + $1 * 60)); }                       # at <minutes from T0> -> epoch
W() { CREW_NOW="$(at "$1")" crew_as s1 "$R" watch --once 2>&1; }   # W <minutes> -> findings
has() { contains "$1" "$2"; }
# night <from> <to> <args> — `watch --wait <args>` as s1 from minute <from>, a round every
# $STEP minutes; `event <minute>` runs before each. Prints what watch printed and "exit=<code> at=<minute>"; "at" is <to> when nothing woke it.
night() {
    local from="$1" to="$2"; shift 2
    ( cd "$R" && export CREW_AS=s1; CREW_NOW="$(at "$from")"; export CREW_NOW
      set -- --wait --every 1 "$@"
      . "$S/lib.sh"; . "$S/watch.sh"
      m="$from"
      sleep() { m=$((m + STEP)); [ "$m" -lt "$to" ] || exit 9; CREW_NOW="$(at "$m")"; event "$m"; }
      trap 'echo "exit=$? at=$m"' EXIT
      event "$m"; set -euo pipefail; watch_main "$@"; exit 0 ) 2>&1
}
event() { :; }
STEP=4
seen() { touch -t "$(date -r "$(at "$2")" +%Y%m%d%H%M.%S 2>/dev/null || date -d "@$(at "$2")" +%Y%m%d%H%M.%S)" "$ST/seen/sid-$1"; }   # seen <name> <minute>
