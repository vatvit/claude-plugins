#!/usr/bin/env bash
# process.sh — the one entry point of process-lifecycle.
#
#   process.sh lint [path]...              check definitions (default: every library); exit 1 on any error
#   process.sh show <process> [path]...    print a process's derived order, call/map children expanded
#   process.sh libraries                   every definitions folder: name, processes, origin (.source.md)
#   process.sh start <process> [name=value]...          start a run: snapshot, inputs; prints what is ready
#   process.sh next <run>                               what to do now
#   process.sh record <run> <id> <event> [value] [--by who] [--via source]   log answer | approve | done | fail
#   process.sh keep <run> <id>...                       a stale question's previous answer, recorded again
#   process.sh request <run> <id> [--exchange]          the text to send to whoever a ready step waits for
#   process.sh contact [who]                            how to reach a person, from the contact layers
#   process.sh status <run>                             every step of the run with its state
#   process.sh runs                                     every run with its state
#   process.sh waits [who]                              what waits for someone or something, across runs
#   process.sh redo <run> <id> [reason]                 the step and everything below it are worked again
#   process.sh set <run> name=value                     change an input; the steps that read it are redone
#   process.sh reviewed <run> <input> [reason]          a reviewed input's change needs no rework
#   process.sh ladder [process]                         steps to move up or down the automation ladder
#
# The format and every lint rule: skills/process/references/format.md.
set -o pipefail
. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

usage() { sed -n '3,20p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

TMPD="$(mktemp -d)" || pl_die "cannot create a temp dir"
trap 'pl_release_all; rm -rf "$TMPD"' EXIT

LIBS="" # file<TAB>library for the loaded definitions; empty when paths were given (one library, no name)

load() { # load <path>... — records of every definition under the paths, in $TMPD/rec
    pl_collect "$@" > "$TMPD/files" || exit 1
    LIBS=""
    pl_records "$TMPD/files" "$TMPD/rec" || pl_die "cannot parse the definitions"
}

load_map() { # load_map <map> — records of every file in a file<TAB>library map
    cut -f1 "$1" > "$TMPD/files"
    LIBS="$1"
    pl_records "$TMPD/files" "$TMPD/rec" || pl_die "cannot parse the definitions"
}

load_libraries() { # load_libraries — every library of the project (definitions in .process-lifecycle.json)
    local d name conf
    pl_libraries > "$TMPD/libs" || exit 1
    set --
    while IFS="$TAB" read -r d conf name; do set -- "$@" "$d" "$name"; done < "$TMPD/libs"
    pl_libmap "$TMPD/libmap" "$@"
    load_map "$TMPD/libmap"
}

cmd_lint() {
    if [ $# -ge 1 ]; then load "$@"; else load_libraries; fi
    lint_loaded
}

lint_loaded() { # the lint report of what was loaded; exit 1 on an error
    awk -v LIBS="$LIBS" -f "$PL_SCRIPTS/graph.awk" -f "$PL_SCRIPTS/lint.awk" "$TMPD/rec" > "$TMPD/found" || pl_die "lint failed"
    LC_ALL=C sort -t "$(printf '\t')" -k1,1 -k2,2n "$TMPD/found" | awk -F '\t' '{ print $1 ":" $2 ": " $3 }'
    local e w n
    e="$(grep -c "$(printf '\t')ERROR " "$TMPD/found" || true)"
    w="$(grep -c "$(printf '\t')WARN " "$TMPD/found" || true)"
    n="$(grep -c '^P' "$TMPD/rec" || true)"
    echo "lint: $e errors, $w warnings in $n processes"
    [ "$e" -eq 0 ]
}

cmd_show() {
    [ $# -ge 1 ] || usage
    local root="$1"; shift
    if [ $# -ge 1 ]; then load "$@"; else load_libraries; fi
    awk -v ROOT="$root" -v LIBS="$LIBS" -f "$PL_SCRIPTS/graph.awk" -f "$PL_SCRIPTS/show.awk" "$TMPD/rec"
}

# ---- runs ------------------------------------------------------------------------------------------

TAB="$(printf '\t')"

# children <run dir> — the ids of the run's child runs, from its spawn rows.
children() {
    awk -F '|' '/^\|/ { e = $4; gsub(/ /, "", e); if (e == "spawn") { v = $5; gsub(/^ +| +$/, "", v); print v } }' "$1/run.md"
}

# runawk <run dir> <mode> [awk -v args...] — run.awk over the run's snapshot and log, with the state and
# digest of each child run (computed the same way, recursively).
runawk() {
    local d="$1" mode="$2" kids files rec vers c; shift 2
    kids="$(mktemp "$TMPD/kids.XXXXXX")"; files="$(mktemp "$TMPD/files.XXXXXX")"; rec="$(mktemp "$TMPD/rec.XXXXXX")"
    vers="$(mktemp "$TMPD/vers.XXXXXX")"; versions "$d" > "$vers"
    for c in $(children "$d"); do
        if [ -f "${d%/*}/$c/run.md" ]; then printf '%s\t%s\n' "$c" "$(runawk "${d%/*}/$c" summary)" >> "$kids"
        else printf '%s\tmissing\t\n' "$c" >> "$kids"; fi
    done
    pl_snapmap "$d/defs" "$files.map"; cut -f1 "$files.map" > "$files"
    pl_records "$files" "$rec" || pl_die "cannot parse the run's snapshot"
    # Byte-wise on every awk (gawk counts characters, the others bytes), so a cut never depends on the awk.
    LC_ALL=C awk -v MODE="$mode" -v LIBS="$files.map" -v LOG="$d/run.md" -v KIDS="$kids" -v VERS="$vers" -v NOW="$(date -u '+%Y-%m-%d %H:%M')" "$@" -f "$PL_SCRIPTS/graph.awk" -f "$PL_SCRIPTS/run.awk" "$rec"
}

# versions <run dir> — name<TAB>checksum for each input whose current value names a file in the project
# (a relative path with no `..`). The file is only checksummed, never run. A child run checks none: its
# parent does, and a change there starts a new child run or waits for review (PLUG-171).
versions() {
    local name v p
    [ -z "$(pl_fm_key "$1/run.md" parent)" ] || return 0
    p="$(pl_project)"
    awk -F '|' 'f && NF >= 6 { n = $3; e = $4; v = $5; gsub(/^ +| +$/, "", n); gsub(/^ +| +$/, "", e); gsub(/^ +| +$/, "", v)
                    if (e == "input") { if (!(n in val)) o[++k] = n; val[n] = v } }
                /^## Log/ { f = 1 }
                END { for (j = 1; j <= k; j++) print o[j] "\t" val[o[j]] }' "$1/run.md" |
    while IFS="$TAB" read -r name v; do
        case "$v" in ""|/*|..|../*|*/../*|*/..) continue ;; esac
        [ -f "$p/$v" ] || continue
        printf '%s\t%s\n' "$name" "$(cksum < "$p/$v" | awk '{ print $1 "-" $2 }')"
    done
}

rundir() { # rundir <run> — the run's directory, or die
    [ -n "${1:-}" ] || usage
    case "$1" in */*|.*) pl_die "not a run id: $1" ;; esac
    local d; d="$(pl_runs_dir)/$1"
    [ -f "$d/run.md" ] || pl_die "no run $1 in $(pl_runs_dir)"
    printf '%s\n' "$d"
}

clean_value() { # clean_value <what> <value> — refuse what would break the log table
    case "$2" in *"|"*) pl_die "a $1 cannot contain |: $2" ;; esac
    case "$2" in *"
"*|*"$TAB"*) pl_die "a $1 is one line with no tabs" ;; esac
    return 0
}

logrow() { # logrow <run dir> <id> <event> <value> <by>
    printf '| %s | %s | %s | %s | %s |\n' "$(pl_now)" "$2" "$3" "$4" "$5" >> "$1/run.md"
}

# settle <run dir> — bring the log up to date: log what run.awk finds missing (skips, finished call/map
# steps) and start new child runs. The caller holds the run's lock. A child's own log is settled when the
# child is driven; the parent reads its state through runawk, which derives it either way.
settle() {
    local d="$1" runs="${1%/*}" out n=0 t a b v w
    while [ "$n" -lt 50 ]; do
        n=$((n + 1))
        out="$(mktemp "$TMPD/settle.XXXXXX")"
        runawk "$d" settle > "$out" || pl_die "cannot read the run: $(cat "$out")"
        [ -s "$out" ] || return 0
        while IFS="$TAB" read -r t a b v w; do
            case "$t" in
                S) logrow "$d" "$a" skip "when $b" process ;;
                R) logrow "$d" "$a" "$b" "$v" process ;;
                C) newchild "$d" "$a" "$b" "$v" "$w" ;;
                I) logrow "$runs/$a" "$b" input "$v" "" ;;
                V) logrow "$d" "$a" version "$b" process ;;
                O) logrow "$d" "$a" reopen "$b" process ;;
            esac
        done < "$out"
    done
    pl_die "the run does not settle: $d"
}

# settle_up <run dir> <why> — settle every parent of a run, nearest first, each under its own lock: a redo
# or a new input inside a child run reopens the call/map that ran it, up the whole chain. It is also the
# user's choice of where rework starts, so a parent's input change waiting for review is logged reviewed
# with <why>. The caller holds no lock.
settle_up() {
    local d="$1" why="$2" p x
    while p="$(pl_fm_key "$d/run.md" parent)"; [ -n "$p" ]; do
        d="${d%/*}/$p"
        [ -f "$d/run.md" ] || return 0
        pl_lock "$d"; settle "$d"
        for x in $(runawk "$d" pending); do logrow "$d" "$x" reviewed "$why" user; done
        settle "$d"; pl_unlock "$d"
    done
}

# newchild <parent dir> <step> <child id> <process> <version> — a child run, pinned to the parent's snapshot.
newchild() {
    local c="${1%/*}/$3"
    mkdir "$c" || pl_die "cannot create the child run $3"
    cp -R "$1/defs" "$c/defs" || pl_die "cannot copy the snapshot to $3"
    printf -- '---\nrun: %s\nprocess: %s\nversion: %s\nstarted: %s\nparent: %s\nnode: %s\n---\n\n## Log\n\n' \
        "$3" "$4" "$5" "$(pl_now)" "${1##*/}" "$2" > "$c/run.md"
    printf '| time | node | event | value | by |\n|---|---|---|---|---|\n' >> "$c/run.md"
    logrow "$1" "$2" spawn "$3" process
}

given() { # given <name> <name=value>... — 0 when the name is among the inputs
    local name="$1" a; shift
    for a in "$@"; do [ "${a%%=*}" = "$name" ] && return 0; done
    return 1
}

cmd_start() {
    [ $# -ge 1 ] || usage
    local root="$1" defs runs a t f lib name id d n lintout ver; shift
    defs="$(pl_defs_dir)" || exit 1; runs="$(pl_runs_dir)"
    [ -d "$defs" ] || pl_die "no definitions directory: $defs"
    for a in "$@"; do
        case "$a" in *=*) ;; *) pl_die "an input is name=value: $a" ;; esac
        clean_value value "${a#*=}"
    done
    load_libraries
    awk -v MODE=start -v ROOT="$root" -v LIBS="$LIBS" -f "$PL_SCRIPTS/graph.awk" -f "$PL_SCRIPTS/run.awk" "$TMPD/rec" > "$TMPD/start" ||
        pl_die "$(cat "$TMPD/start")"
    mkdir -p "$TMPD/defs"
    while IFS="$TAB" read -r t f name lib; do
        [ "$t" = F ] || continue
        mkdir -p "$TMPD/defs${lib:+/$lib}" && cp "$f" "$TMPD/defs${lib:+/$lib}/$name.md" || pl_die "cannot write the snapshot"
    done < "$TMPD/start"
    pl_snapmap "$TMPD/defs" "$TMPD/snapmap"
    load_map "$TMPD/snapmap"
    if ! lintout="$(lint_loaded 2>&1)"; then
        printf '%s\n' "$lintout" >&2
        case "$lintout" in *"ERROR uncovered"*)
            echo "process-lifecycle: started on its own, a sub-process has no caller to approve its AI steps: start the process that calls it, or give it an approval of its own" >&2 ;;
        esac
        pl_die "$root does not pass lint; not started"
    fi
    for a in "$@"; do
        grep -qx "I$TAB${a%%=*}" "$TMPD/start" || pl_die "${a%%=*} is not an input of $root"
    done
    while IFS="$TAB" read -r t name; do
        [ "$t" = I ] || continue
        given "$name" "$@" || pl_die "$root needs input $name: start $root $name=<value>"
    done < "$TMPD/start"
    mkdir -p "$runs" || pl_die "cannot create $runs"
    ver="$(awk -F '\t' '$1 == "V" { print $3; exit }' "$TMPD/start")"
    root="$(awk -F '\t' '$1 == "V" { print $2; exit }' "$TMPD/start")"
    id="$(printf '%s' "$root" | tr / -)-$(date -u +%Y%m%d-%H%M%S)"; d="$runs/$id"; n=1
    while ! mkdir "$d" 2>/dev/null; do
        n=$((n + 1)); [ "$n" -lt 100 ] || pl_die "cannot create a run in $runs"; d="$runs/$id-$n"
    done
    id="${d##*/}"
    mv "$TMPD/defs" "$d/defs" || pl_die "cannot write the run's snapshot in $d"
    {
        printf -- '---\nrun: %s\nprocess: %s\nversion: %s\nstarted: %s\n---\n\n## Log\n\n' "$id" "$root" "$ver" "$(pl_now)"
        printf '| time | node | event | value | by |\n|---|---|---|---|---|\n'
    } > "$d/run.md"
    for a in "$@"; do logrow "$d" "${a%%=*}" input "${a#*=}" ""; done
    cmd_next "$id"
}

cmd_next() {
    local d; d="$(rundir "${1:-}")" || exit 1
    pl_lock "$d"; settle "$d"; import_answers "$d"; pl_unlock "$d"
    runawk "$d" next
}

cmd_status() {
    local d; d="$(rundir "${1:-}")" || exit 1
    pl_lock "$d"; settle "$d"; pl_unlock "$d"
    runawk "$d" status
}

# exchange_dir — the exchange folder (`exchange` in .process-lifecycle.json); 1 when none is configured.
exchange_dir() {
    local proj v
    proj="$(pl_project)"; v="$(pl_json_str "$proj/.process-lifecycle.json" exchange)"
    [ -n "$v" ] || return 1
    case "$v" in /*) printf '%s\n' "$v" ;; *) printf '%s\n' "$proj/$v" ;; esac
}

# request <run> <step> [--exchange] — the text to send to whoever a ready question or approval waits
# for; with --exchange, also written as the owner's request file <exchange>/<run>/<step>.request.md.
cmd_request() {
    [ $# -ge 2 ] && [ $# -le 3 ] || usage
    local d v ex f
    d="$(rundir "$1")" || exit 1
    if [ $# -eq 3 ]; then
        [ "$3" = --exchange ] || usage
        ex="$(exchange_dir)" || pl_die "no exchange folder: set exchange in .process-lifecycle.json"
    fi
    pl_lock "$d"; settle "$d"; import_answers "$d"; pl_unlock "$d"
    v="$(runawk "$d" request -v NODE="$2")" || pl_die "$v"
    printf '%s\n' "$v"
    [ -n "$ex" ] || return 0
    f="$ex/${d##*/}/$2.request.md"
    mkdir -p "${f%/*}" || pl_die "cannot create ${f%/*}"
    printf -- '---\nrun: %s\nstep: %s\n---\n\n%s\n\nAnswer in %s.<your name>.answer.md beside this file:\n---\nvalue: <your answer>\n---\n' \
        "${d##*/}" "$2" "$v" "$2" > "$TMPD/request"
    if ! cmp -s "$TMPD/request" "$f"; then mv "$TMPD/request" "$f" || pl_die "cannot write $f"; fi
    echo "written: $f"
}

# import_answers <run dir> — log every valid answer file in the run's exchange folder that is not in the
# log yet: <step>.<who>.answer.md with value: in its frontmatter, validated as record does, logged
# `<who> via exchange <run>/<file>`. A file in the log is never read again; nothing is deleted. A file that
# does not validate is reported and left. The caller holds the run's lock.
import_answers() {
    local d="$1" ex run f rel base step who v kd ev msg
    ex="$(exchange_dir)" || return 0
    run="${d##*/}"
    [ -d "$ex/$run" ] || return 0
    for f in "$ex/$run"/*.answer.md; do
        [ -f "$f" ] || continue
        rel="$run/${f##*/}"
        grep -qF "via exchange $rel |" "$d/run.md" && continue
        base="${f##*/}"; base="${base%.answer.md}"; step="${base%%.*}"; who="${base#*.}"
        case "$who" in ""|"$base"|*[!A-Za-z0-9._-]*) echo "exchange: $rel: name it <step>.<who>.answer.md" >&2; continue ;; esac
        v="$(pl_fm_key "$f" value)"
        case "$v" in *"|"*|*"$TAB"*) echo "exchange: $rel: a value cannot contain | or a tab" >&2; continue ;; esac
        kd="$(runawk "$d" kindof -v NODE="$step")" || { echo "exchange: $rel: $kd" >&2; continue; }
        case "$kd" in
            question) ev=answer ;;
            approval) ev=approve ;;
            *) echo "exchange: $rel: $step is a $kd: only a question or an approval is answered" >&2; continue ;;
        esac
        if ! msg="$(runawk "$d" check -v NODE="$step" -v EVENT="$ev" -v VALUE="$v")"; then
            case "$msg" in *" is already "*) ;; *) echo "exchange: $rel: $msg" >&2 ;; esac
            continue
        fi
        logrow "$d" "$step" "$ev" "$msg" "$who via exchange $rel"
        settle "$d"
    done
}

cmd_record() {
    [ $# -ge 3 ] || usage
    local d id="$2" event="$3" value="" by="" via="" v
    d="$(rundir "$1")" || exit 1; shift 3
    while [ $# -gt 0 ]; do
        case "$1" in
            --by) [ $# -ge 2 ] || usage; by="$2"; shift 2 ;;
            --via) [ $# -ge 2 ] || usage; via="$2"; shift 2 ;;
            *) [ -z "$value" ] || pl_die "one value only: $1"; value="$1"; shift ;;
        esac
    done
    case "$event" in answer|approve|done|fail) ;; *) pl_die "unknown event $event: answer, approve, done or fail" ;; esac
    clean_value value "$value"; clean_value "--by" "$by"; clean_value "--via" "$via"
    [ -z "$via" ] || by="${by:+$by }via $via"
    pl_lock "$d"
    settle "$d"
    v="$(runawk "$d" check -v NODE="$id" -v EVENT="$event" -v VALUE="$value")" || pl_die "$v"
    logrow "$d" "$id" "$event" "$v" "$by"
    settle "$d"
    pl_unlock "$d"
    echo "recorded: $id $event${v:+ $v}"
}

# redo <run> <id> [reason] — log a reset: the step and every step below it are stale and worked again.
cmd_redo() {
    [ $# -ge 2 ] || usage
    local d id="$2" why="${3:-redo}" v
    d="$(rundir "$1")" || exit 1
    clean_value reason "$why"
    pl_lock "$d"; settle "$d"
    v="$(runawk "$d" redo -v NODE="$id")" || pl_die "$v"
    logrow "$d" "$id" reset "$why" user
    settle "$d"; pl_unlock "$d"
    settle_up "$d" "redo in ${d##*/} $id: $why"
    echo "reset: $id and everything below it ($why)"
}

# set <run> name=value — a new value for an input; the steps that read it go stale.
cmd_set() {
    [ $# -eq 2 ] || usage
    local d a="$2" v
    d="$(rundir "$1")" || exit 1
    case "$a" in *=*) ;; *) pl_die "an input is name=value: $a" ;; esac
    clean_value value "${a#*=}"
    pl_lock "$d"; settle "$d"
    v="$(runawk "$d" setcheck -v NAME="${a%%=*}" -v VALUE="${a#*=}")" || pl_die "$v"
    if [ "$v" = same ]; then pl_unlock "$d"; echo "unchanged: ${a%%=*}"; return 0; fi
    logrow "$d" "${a%%=*}" input "${a#*=}" user
    settle "$d"; pl_unlock "$d"
    settle_up "$d" "set in ${d##*/} $a"
    echo "set: $a"
}

# reviewed <run> <input> [reason] — the change of an input the process reviews needs no rework.
cmd_reviewed() {
    [ $# -ge 2 ] && [ $# -le 3 ] || usage
    local d name="$2" why="${3:-no rework needed}" v
    d="$(rundir "$1")" || exit 1
    clean_value reason "$why"
    pl_lock "$d"; settle "$d"
    v="$(runawk "$d" reviewcheck -v NAME="$name")" || pl_die "$v"
    logrow "$d" "$name" reviewed "$why" user
    settle "$d"; pl_unlock "$d"
    echo "reviewed: $name ($why)"
}

# keep <run> <id>... — record a stale question's previous answer again, step by step in the order given (a
# later step may need an earlier one), each checked as record checks it. Logged as an answer, by "kept".
cmd_keep() {
    [ $# -ge 2 ] || usage
    local d id v
    d="$(rundir "$1")" || exit 1; shift
    pl_lock "$d"; settle "$d"
    for id in "$@"; do
        v="$(runawk "$d" keep -v NODE="$id")" || pl_die "$v"
        v="$(runawk "$d" check -v NODE="$id" -v EVENT=answer -v VALUE="$v")" || pl_die "$v"
        logrow "$d" "$id" answer "$v" kept
        settle "$d"
        echo "kept: $id $v"
    done
    pl_unlock "$d"
}

# threshold <key> <default> — a whole number from .process-lifecycle.json, or the default.
threshold() {
    local v
    v="$(pl_json_str "$(pl_project)/.process-lifecycle.json" "$1")"
    [ -n "$v" ] || v="$2"
    case "$v" in *[!0-9]*) pl_die "$1 in .process-lifecycle.json is a whole number, not $v" ;; esac
    printf '%s\n' "$v"
}

# ladder [process] — steps to move up or down the ladder, from every run's telemetry (ladder.awk).
cmd_ladder() {
    local runs d up down min
    up="$(threshold ladderUp 5)" || exit 1; down="$(threshold ladderDown 30)" || exit 1; min="$(threshold ladderMin 3)" || exit 1
    runs="$(pl_runs_dir)"
    : > "$TMPD/tele"
    if [ -d "$runs" ]; then
        for d in "$runs"/*/; do
            d="${d%/}"
            [ -f "$d/run.md" ] || continue
            runawk "$d" telemetry >> "$TMPD/tele" 2>/dev/null || true
        done
    fi
    LC_ALL=C sort -t "$TAB" -k2,2 -k1,1 "$TMPD/tele" |
        awk -v UP="$up" -v DOWN="$down" -v MIN="$min" -v FILTER="${1:-}" -f "$PL_SCRIPTS/ladder.awk"
}

# libraries — every library of the project: name, folder, how many processes, and its origin from the
# folder's .source.md (read as data). A connected library is read-only unless its card says otherwise.
cmd_libraries() {
    local d conf name n src line v
    pl_libraries > "$TMPD/libs" || exit 1
    while IFS="$TAB" read -r d conf name; do
        n="$(pl_collect "$d" | awk 'END { print NR }')"
        line="${name:-(project)}  $conf  $n process"; [ "$n" = 1 ] || line="${line}es"
        src="$d/.source.md"
        v="$(pl_fm_key "$src" provider)"; [ -z "$v" ] || line="$line  $v"
        v="$(pl_fm_key "$src" remote-url)"; [ -z "$v" ] || line="$line $v"
        v="$(pl_fm_key "$src" writes)"; [ -n "$v" ] || { [ -z "$name" ] || v=never; }
        [ -z "$v" ] || line="$line  writes $v"
        v="$(pl_fm_key "$src" scope)"; [ -z "$v" ] || line="$line  scope $v"
        printf '%s\n' "$line"
    done < "$TMPD/libs"
}

# contact [who] — how to reach a person, merged from the contact layers, narrowest first: the user's
# own file (per account, never committed by the plugin), then the files in `contacts` in
# .process-lifecycle.json in order (project, team, company). Key by key the first layer that sets it
# wins. With no name, everyone recorded. Read only; a missing layer is noted and skipped.
cmd_contact() {
    [ $# -le 1 ] || usage
    local proj l f label
    proj="$(pl_project)"
    : > "$TMPD/layers"
    f="${CLAUDE_CONFIG_DIR:-${HOME:-/nonexistent}/.claude}/process-lifecycle/contacts.md"
    [ -r "$f" ] && printf '%s\t%s\n' "$f" user >> "$TMPD/layers"
    pl_json_list "$proj/.process-lifecycle.json" contacts > "$TMPD/conf"
    while IFS= read -r l; do
        case "$l" in /*) f="$l" ;; *) f="$proj/$l" ;; esac
        if [ -r "$f" ]; then printf '%s\t%s\n' "$f" "$l" >> "$TMPD/layers"
        else echo "contacts: no such file $l (contacts in .process-lifecycle.json); skipped" >&2; fi
    done < "$TMPD/conf"
    : > "$TMPD/contacts"
    while IFS="$TAB" read -r f label; do
        awk -v L="$label" '
            /^### / { who = $0; sub(/^### +/, "", who); sub(/[ ]+$/, "", who); next }
            /^#/ { who = ""; next }
            who != "" && match($0, /^[A-Za-z0-9_-]+:/) {
                v = substr($0, RLENGTH + 1); gsub(/^[ ]+|[ ]+$/, "", v)
                print who "\t" substr($0, 1, RLENGTH - 1) "\t" v "\t" L
            }' "$f" >> "$TMPD/contacts"
    done < "$TMPD/layers"
    awk -F '\t' -v WHO="${1:-}" '
        WHO == "" { if (!(($1 "") in seen)) { seen[$1 ""] = 1; print $1 } next }
        ($1 "") == WHO && !(($2 "") in got) { got[$2 ""] = 1; n++; print "  " $2 ": " $3 "  (" $4 ")" }
        END {
            if (WHO == "") exit
            if (!n) { print WHO ": no way to reach them is recorded; ask the user, who passes the request on (L0)"; exit 1 }
        }' "$TMPD/contacts" > "$TMPD/out"
    l=$?
    [ -z "${1:-}" ] || [ "$l" -ne 0 ] || echo "$1"
    cat "$TMPD/out"
    return "$l"
}

cmd_runs() {
    local runs d s
    runs="$(pl_runs_dir)"
    [ -d "$runs" ] || { echo "no runs in $runs"; return 0; }
    for d in "$runs"/*/; do
        d="${d%/}"
        [ -f "$d/run.md" ] || continue
        s="$(runawk "$d" state 2>/dev/null)" || s="unreadable"
        printf '%-48s %-10s %s\n' "${d##*/}" "$s" "$(awk '/^process:/ { print $2; exit }' "$d/run.md")"
    done
}

# waits [who] — every ready step across the project's runs that waits for someone or something, grouped
# by who: a person, user, time or check. Each run is settled first, and its exchange answers read.
cmd_waits() {
    local runs d who="${1:-}" w step what
    runs="$(pl_runs_dir)"
    [ -d "$runs" ] || { echo "no runs in $runs"; return 0; }
    : > "$TMPD/waits"
    for d in "$runs"/*/; do
        d="${d%/}"
        [ -f "$d/run.md" ] || continue
        pl_lock "$d"; settle "$d"; import_answers "$d"; pl_unlock "$d"
        runawk "$d" waits 2>/dev/null | while IFS="$TAB" read -r w step what; do
            printf '%s\t%s\t%s\t%s\n' "$w" "${d##*/}" "$step" "$what"
        done >> "$TMPD/waits"
    done
    LC_ALL=C sort -t "$TAB" -k1,1 -k2,2 "$TMPD/waits" | while IFS="$TAB" read -r w d step what; do
        [ -z "$who" ] || [ "$w" = "$who" ] || continue
        printf '%s: %s %s (%s)\n' "$w" "$d" "$step" "$what"
    done
}

case "${1:-}" in
    waits) shift; cmd_waits "$@" ;;
    redo) shift; cmd_redo "$@" ;;
    set) shift; cmd_set "$@" ;;
    reviewed) shift; cmd_reviewed "$@" ;;
    keep) shift; cmd_keep "$@" ;;
    ladder) shift; cmd_ladder "$@" ;;
    libraries) shift; cmd_libraries "$@" ;;
    lint) shift; cmd_lint "$@" ;;
    show) shift; cmd_show "$@" ;;
    start) shift; cmd_start "$@" ;;
    next) shift; cmd_next "$@" ;;
    record) shift; cmd_record "$@" ;;
    request) shift; cmd_request "$@" ;;
    contact) shift; cmd_contact "$@" ;;
    status) shift; cmd_status "$@" ;;
    runs) shift; cmd_runs "$@" ;;
    *) usage ;;
esac
