#!/usr/bin/env bash
# Set rows of a task's workflow table: a step's status and, when given, its note. The one writer of the
# table, so closing a task is one call instead of a hand edit per row (PLUG-192).
#
# Usage: set-step.sh <tasksDir> <prefix> <id> <step> <status> [note]
#        set-step.sh <tasksDir> <prefix> <id> --stdin      rows on stdin: step<TAB>status[<TAB>note]
#
#   step    the row's number or its name. A name matches in any case, with spaces, hyphens and
#           underscores ignored ("tech-debt" = "Tech Debt").
#   status  done | skipped | in-progress | —   (`-` is read as `—`)
#   note    replaces the Notes cell; left out, the cell is kept; empty, it is cleared. A `|` in it is
#           escaped, a line break becomes a space.
#
# All rows or none: an unknown step or status, a row named twice, or a name matching two rows writes
# nothing and exits 2. Exit 1: an unknown task, or a task with no workflow table.
# Only the named rows change; every other byte of the file is kept, and a file whose rows already say
# so is not touched. Atomic: a temp file beside the task, then mv. The task's own `status:` is not this
# script's business: set-status.sh writes it.
#
# Output (key=value):
#   id=PLUG-012
#   step=30 Assessment: — -> done          (one per row named)
#   current_step=Implementation            (first row neither done nor skipped; empty when none is left)
set -euo pipefail

if [ "${1:-}" = "--help" ]; then
    sed -n '2,/^set -euo/p' "$0" | sed 's/^# \{0,1\}//; $d'
    exit 0
fi

USAGE="Usage: set-step.sh <tasksDir> <prefix> <id> <step> <status> [note] | <id> --stdin"
TASKS_DIR="${1:?$USAGE}"
PREFIX="${2:?$USAGE}"
RAW_ID="${3:?$USAGE}"
STEP="${4:?$USAGE}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

meta=$("$SCRIPT_DIR/resolve-task.sh" "$TASKS_DIR" "$PREFIX" "$RAW_ID") || exit 1
ID=$(printf '%s\n' "$meta"   | grep '^id='   | head -1 | cut -d= -f2- || true)
FILE=$(printf '%s\n' "$meta" | grep '^file=' | head -1 | cut -d= -f2- || true)

REQ="$(mktemp "${TMPDIR:-/tmp}/set-step.XXXXXX")"
TMP="$(mktemp "$(dirname "$FILE")/.set-step.XXXXXX")"
trap 'rm -f "$REQ" "$TMP"' EXIT

# One request per line: step, status, 1 when a note is given, the note. Read by awk with split on
# tab, never by `IFS=$'\t' read`, which folds an empty field.
oneline() { local s="$1"; s="${s//$'\r'/ }"; s="${s//$'\n'/ }"; printf '%s' "${s//$'\t'/ }"; }
if [ "$STEP" = "--stdin" ]; then
    [ $# -eq 4 ] || { echo "$USAGE" >&2; exit 2; }
    cat > "$REQ"
else
    [ $# -ge 5 ] || { echo "$USAGE" >&2; exit 2; }
    if [ $# -ge 6 ]; then
        printf '%s\t%s\t%s\n' "$(oneline "$STEP")" "$(oneline "$5")" "$(oneline "$6")" > "$REQ"
    else
        printf '%s\t%s\n' "$(oneline "$STEP")" "$(oneline "$5")" > "$REQ"
    fi
fi

# Steps and notes reach awk as data: the request file and ENVIRON, never the program text.
rc=0
REQ_FILE="$REQ" OUT_FILE="$TMP" ID="$ID" LC_ALL=C awk "$_TASK_WF_AWK"'
function fail(m) { print "set-step: " m > "/dev/stderr"; bad = 1 }
function esc_pipe(s,   o, i, c) {
    o = ""
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "|" && substr(s, i - 1, 1) != "\\") o = o "\\"
        o = o c
    }
    return o
}
BEGIN {
    while ((getline l < ENVIRON["REQ_FILE"]) > 0) {
        sub(/\r$/, "", l)
        if (l ~ /^[ \t]*$/) continue
        n = split(l, a, "\t")
        if (n < 2) { fail("a row needs a step and a status: " l); continue }
        st = wf_trim(a[2]); if (st == "-") st = "\342\200\224"
        if (st != "done" && st != "skipped" && st != "in-progress" && st != "\342\200\224") {
            fail("unknown status \"" a[2] "\" for step " a[1] " (done, skipped, in-progress, -)"); continue }
        nr++; QS[nr] = wf_trim(a[1]); QT[nr] = st; QH[nr] = (n >= 3); QO[nr] = (n >= 3) ? wf_trim(a[3]) : ""
        QHIT[nr] = 0
    }
    close(ENVIRON["REQ_FILE"])
    if (!nr && !bad) fail("no rows given")
}
{ L[++nl] = $0 }
END {
    for (i = 1; i <= nl; i++) {
        if (!(wf_line(L[i]) && wf_row(L[i]))) continue
        rows++
        for (r = 1; r <= nr; r++) {
            if ((QS[r] "") != (WN "") && wf_key(QS[r]) != wf_key(WS)) continue
            QHIT[r]++
            if (i in ROW) { fail("row " WN " " WS " is named twice"); continue }
            ROW[i] = r; OLDT[i] = WT; NUM[i] = WN; NAME[i] = WS; NOTE[i] = WO
        }
    }
    if (!rows) { print "set-step: " ENVIRON["ID"] " has no workflow table" > "/dev/stderr"; exit 1 }
    for (r = 1; r <= nr; r++) {
        if (QHIT[r] == 0) fail("no step \"" QS[r] "\" in " ENVIRON["ID"] "'"'"'s workflow table")
        if (QHIT[r] > 1)  fail("\"" QS[r] "\" matches " QHIT[r] " rows; name it by number")
    }
    if (bad) exit 2
    out = ENVIRON["OUT_FILE"]; print "id=" ENVIRON["ID"]; WFIN = 0; cur = ""; seen = 0
    for (i = 1; i <= nl; i++) {
        l = L[i]
        if (i in ROW) {
            r = ROW[i]; note = QH[r] ? esc_pipe(QO[r]) : NOTE[i]
            l = "| " NUM[i] " | " NAME[i] " | " QT[r] " | " (note == "" ? "|" : note " |")
            print "step=" NUM[i] " " NAME[i] ": " OLDT[i] " -> " QT[r]
        }
        if (wf_line(l) && wf_row(l) && !seen && WT != "done" && WT != "skipped") { cur = WS; seen = 1 }
        print l > out
    }
    close(out)
    print "current_step=" cur
}' "$FILE" || rc=$?
[ "$rc" -eq 0 ] || exit "$rc"

# Keep the file's last-line ending: awk ends every line with a newline.
if [ -n "$(tail -c 1 "$FILE")" ]; then
    head -c "$(( $(wc -c < "$TMP") - 1 ))" "$TMP" > "$TMP.n" && mv "$TMP.n" "$TMP"
fi
if cmp -s "$FILE" "$TMP"; then rm -f "$TMP"; else mv "$TMP" "$FILE"; fi
