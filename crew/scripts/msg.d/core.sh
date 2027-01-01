# Core message kinds. Sourced by msg.sh: FROM, TO and msg_head are set.

# handoff [--task ID] [--msg-file F] [--for NAME] — the path list, commit message and test-first proof. --for: a lead
# passes on the work of one of its people, which it has accepted; the paths are that member's
msg_handoff() {
    local task="" mf="" paths n f who="$FROM"
    while [ $# -gt 0 ]; do
        case "$1" in --task) task="${2:-}"; shift 2 ;; --msg-file) mf="${2:-}"; shift 2 ;; --for) who="$(name_for "${2:-}")"; shift 2 ;; *) die "handoff: unknown argument $1" ;; esac
    done
    [ "$who" = "$FROM" ] || [ "$(boss_of "$who")" = "$FROM" ] || die "handoff --for: $(display_of "$who") is not one of your people"
    paths="$(my_dirty "$who")"
    n="$(printf '%s' "$paths" | grep -c . || true)"
    msg_head HANDOFF "$TO" "${task:+$task }ready to land"
    [ "$who" = "$FROM" ] || echo "work of $(speaker_of "$who"), accepted by me"
    echo "paths ($n):"
    printf '%s\n' "$paths" | sed '/^$/d; s/^/  /'
    echo "commit message:"
    if [ -n "$mf" ] && [ -f "$mf" ]; then sed 's/^/  /' "$mf"; else echo "  <fill: type(scope): summary${task:+ — $task}>"; fi
    echo "test-first: failing on HEAD: <fill: test + its failure> · deliberate bug caught: <fill>"
    echo "verified: <fill: suite + result line>"
    for f in $(declare -F | sed -n 's/^declare -f \(msg_handoff_extra_.*\)$/\1/p'); do "$f" "$who"; done
}

# decision <text> [--by user|coordinator|lead] — to be recorded in the task file as written
msg_decision() {
    local by=coordinator text=""
    while [ $# -gt 0 ]; do
        case "$1" in --by) by="${2:-}"; shift 2 ;; *) text="$text${text:+ }$1"; shift ;; esac
    done
    case "$by" in user) by="the user's" ;; lead) by="the lead's ($(display_of "$FROM"))" ;; *) by="the coordinator's" ;; esac
    msg_head DECISION "$TO" "$by"
    echo "$text"
    echo "record it in the task file as $by decision, verbatim."
}

# ask <question> — to the lead; its mailbox copy (--send) is how the watchdog knows this session waits for an answer
msg_ask() {
    [ $# -gt 0 ] || die "ask <question>"
    msg_head ASK "$TO"
    echo "$*"
    echo "my proposal: <fill: the answer I would choose, and why>"
    echo "answer with: crew msg status --to $FROM --send \"<answer>\""
}

# status <text> [--task ID] — progress for the coordinator's picture, not a decision: nothing to record (PLUG-106)
msg_status() {
    local task="" text=""
    while [ $# -gt 0 ]; do
        case "$1" in --task) task="${2:-}"; shift 2 ;; *) text="$text${text:+ }$1"; shift ;; esac
    done
    msg_head STATUS "$TO" "$task"
    echo "$text"
    echo "for information — nothing to record (a decision goes as: msg decision)."
}

# stop <HH:MM> — a hard stop time
msg_stop() {
    msg_head "STOP TIME" "$TO" "${1:?stop needs HH:MM}"
    echo "finish by ${1}, or stop between runs; hand off what is green, leave nothing failing in the tree."
}
