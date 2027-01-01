#!/usr/bin/env bash
# Leads and their teams (PLUG-222): `lead=` in a member's sessions/<name>. One crew and one coordinator stay:
# a lead assigns to its people, accepts their work and answers them; the coordinator keeps the shared tree.
# At most lead → worker-lead → worker: every level retells the task and costs tokens.
# The readers (lead_of, people_of, boss_of, team_note) are in lib.sh; the rules in references/teams.md.
#
# Sourced (by whoami, status): lead_left, lead_tree. Executed (via crew.sh): the CLI below.
# help: lead — the teams as a tree
# help: lead <NAME> [--for MEMBER] — NAME leads this session (or MEMBER: the coordinator sets it), on the user's word
# help: lead --clear [--for MEMBER] — no lead: back to the coordinator's team

[ -n "${CREW_LIB_DIR:-}" ] || . "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib.sh"

lead_refuse() { # <member> <lead> — why <lead> cannot lead <member>; empty when it can
    local top p
    [ -f "$STATE/sessions/$2" ] || { echo "no session '$2' in this crew"; return 0; }
    [ "$1" != "$2" ] || { echo "$1 cannot lead itself"; return 0; }
    [ "$(sess_get "$1" role)" != coordinator ] || { echo "$1 is the coordinator: it answers to the user"; return 0; }
    top="$(lead_of "$2")"
    [ "$top" != "$1" ] || { echo "$2 is led by $1: two members cannot lead each other"; return 0; }
    if [ -n "$top" ]; then
        [ -z "$(lead_of "$top")" ] || { echo "$2 is the worker of a worker-lead ($top): a third level"; return 0; }
        [ -z "$(people_of "$1")" ] || { echo "$1 has people and $2 has a lead: a third level"; return 0; }
    fi
    for p in $(people_of "$1"); do
        [ -z "$(people_of "$p")" ] || { echo "$1 leads $p, who has people too: a third level"; return 0; }
    done
}
_lead_set() { # <member> <lead|""> — under the sessions lock
    local why=""
    [ -z "$2" ] || why="$(lead_refuse "$1" "$2")"
    [ -z "$why" ] || { echo "lead: REFUSED — $why" >&2; return 1; }
    sess_set "$1" lead "$2"
}
# lead_left <name> — it leaves the crew: its people go to its own lead, else to the coordinator, and are told by mail
lead_left() {
    local p up to
    up="$(lead_of "$1")"; load_area inbox
    for p in $(people_of "$1"); do
        sess_set "$p" lead "$up"
        to="$(boss_of "$p")"; [ "$to" != "$1" ] || to=""
        declare -F mail_send >/dev/null && mail_send "$1" "$p" lead <<MAIL
$(head_of "$1" "$p"): LEAD — $(display_of "$1") left the crew. You now answer to $([ -n "$to" ] && display_of "$to" || echo "the user"). Your task stays yours.
MAIL
    done
    return 0
}

_lead_branch() { # <name> <indent>
    local p t c=""
    t="$(sess_get "$1" task)"; [ "$(sess_get "$1" role)" != coordinator ] || c=" · coordinator"
    echo "$2$(speaker_of "$1")$c${t:+ on $t}"
    for p in $(people_of "$1"); do _lead_branch "$p" "$2  "; done
}
lead_tree() { # the coordinator with its people and every member that has neither lead nor people, then the other top leads
    local n c; c="$(coordinator)"
    [ -z "$c" ] || _lead_branch "$c" ""
    for n in $(sess_names); do
        [ "$n" != "$c" ] && [ -z "$(lead_of "$n")$(people_of "$n")" ] && _lead_branch "$n" "${c:+  }"
    done
    for n in $(sess_names); do
        [ "$n" != "$c" ] && [ -z "$(lead_of "$n")" ] && [ -n "$(people_of "$n")" ] && _lead_branch "$n" ""
    done
    return 0
}

lead_main() {
    local me who="" lead="" clear=0
    crew_init; need_active
    [ $# -gt 0 ] || { lead_tree; return 0; }
    me="$(me)"
    while [ $# -gt 0 ]; do
        case "$1" in
            --clear) clear=1 ;;
            --for) who="$(name_for "${2:-}")"; shift ;;
            -*) die "unknown option: $1" ;;
            *) [ -z "$lead" ] || die "one lead only"; lead="$(name_for "$1")" ;;
        esac
        shift
    done
    who="${who:-$me}"
    [ -f "$STATE/sessions/$who" ] || die "no session '$who' in this crew"
    [ "$who" = "$me" ] || [ "$(sess_get "$me" role)" = coordinator ] || die "only the coordinator sets another member's lead"
    if [ "$clear" -eq 1 ]; then [ -z "$lead" ] || die "lead --clear takes no name"
    else [ -n "$lead" ] || die "lead <NAME> [--for MEMBER] | lead --clear [--for MEMBER]"; fi
    with_lock sessions _lead_set "$who" "$lead"
    lead="$(boss_of "$who")"
    echo "lead: $(display_of "$who") answers to $([ -n "$lead" ] && display_of "$lead" || echo "the user")"
}

if is_main; then set -euo pipefail; lead_main "$@"; fi
