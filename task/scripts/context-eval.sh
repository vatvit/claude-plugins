#!/usr/bin/env bash
# context-eval.sh — how many of a project's binding quotes the context extract shows (PLUG-199). Runs
# context-gather.sh once per golden case and reports found / missed. Read-only; every param is data.
#
# Usage: context-eval.sh <tasksDir> <prefix> <cases-file> [--baseline FILE] [context-gather options]
#   <cases-file>      one case a line: <id or topic><TAB><phrase>[<TAB>note[<TAB>words]]; '#' comments, blank
#                     lines and CRLF are fine. The phrase is a few words of the quote exactly as the source file
#                     has them; the case is found when the extract holds it. "words" is that case's --words.
#                     The file lives in the project measured, never in this plugin.
#   --baseline FILE   an earlier run's output: names each case lost or gained (by case number and id), ranking
#                     found > pointed > missed, so found -> pointed is a loss too
#   any other option  passed to context-gather.sh for every case (--max, --marker, --docs, …)
#
# Output, tab-separated: case, id, result, section (words, linked (<link>), related, deps, docs, pointer (<label>),
# own), at (file:line of the row that holds the phrase: tells a hit through a copy from the real one), extract
# bytes, note; then "found N of M; pointed P; own O" with the byte range of the found ones. Results:
#   found    the extract shows the quote: it is read.
#   pointed  a pointer row names its line and does not show it: it counts only if the reader opens the line.
#            Keep it apart from found in every report; their sum is a ceiling, not what was read.
#   own      only in the task's own file, which the extract leaves out since the reader has it open.
#   MISSED   none of these; error: context-gather.sh failed. The phrase is never printed, so a
# run can be shared without the user's words. Exit 0 on any recall; 2 on a bad case file or option.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"
usage_err() { echo "ERROR: $1" >&2; exit 2; }
[ $# -ge 3 ] || usage_err "usage: context-eval.sh <tasksDir> <prefix> <cases-file> [--baseline FILE] [context-gather options]"
TASKS_DIR="$1"; PREFIX="$2"; CASES="$3"; shift 3
BASE=""; declare -a PASS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --baseline) [ -n "${2:-}" ] || usage_err "--baseline takes a file"; BASE="$2"; shift 2 ;;
        *) PASS[${#PASS[@]}]="$1"; shift ;;
    esac
done
[ -f "$CASES" ] || usage_err "no case file: $CASES"
[ -z "$BASE" ] || [ -f "$BASE" ] || usage_err "no baseline file: $BASE"

# Validate the whole file first: a half-run is worse than none.
bad="$(awk -F'\t' '{ sub(/\r$/, "") } /^[ \t]*(#|$)/ { next } { n++ } NF < 2 || $1 == "" || $2 == "" { print NR; exit }
                   END { if (!bad && n == 0) print "none" }' "$CASES")"
[ "$bad" != "none" ] || usage_err "no cases in $CASES"
[ -z "$bad" ] || usage_err "$CASES:$bad: a case is <id><TAB><phrase>[<TAB>note[<TAB>words]]"

# the extract prints paths relative to the project, found the way context-gather.sh finds it
PROJ="$(git -C "$TASKS_DIR" rev-parse --show-toplevel 2>/dev/null || (cd "$TASKS_DIR/.." && pwd))"
OUT="$(mktemp "${TMPDIR:-/tmp}/context-eval.XXXXXX")"; trap 'rm -f "$OUT" "$OUT.run"' EXIT
# has(T, ln, w, p) -> 1 when line ln of T holds the phrase, read with up to w lines after it: a quote runs
# on to a blank line. One rule for the pointed lines and for the own file; callers try w = 0 before w = 3,
# so the line holding the phrase itself is named, not the line before it.
AWK_HAS='function has(T, ln, w, p,  u, j) {
    u = T[ln]; if (u !~ /[^ \t]/) return 0
    for (j = 1; j <= w && T[ln + j] ~ /[^ \t]/; j++) u = u " " T[ln + j]
    gsub(/[ \t]+/, " ", u); return index(u, p) > 0
}'
# own_at <id> <phrase> -> file:line of the phrase in the task's own file: the extract leaves that file out,
# since the reader has it open, so a quote there is neither found nor missed (PLUG-201)
own_at() {
    local d f r id
    d="$(cd "$TASKS_DIR" 2>/dev/null && pwd -P)" || return 0
    r="$(cd "$PROJ" 2>/dev/null && pwd -P)" || r="$PROJ"
    id="$(task_canonical_id "$PREFIX" "$1" 2>/dev/null)" || return 0   # the one id rule of the plugin (PLUG-207)
    f="$d/$id.md"; [ -f "$f" ] || return 0
    P="$2" F="${f#"$r"/}" awk "$AWK_HAS"'
            { T[NR] = $0 }
            END { for (w = 0; w <= 3; w += 3) for (i = 1; i <= NR; i++)
                      if (has(T, i, w, ENVIRON["P"])) { print ENVIRON["F"] ":" i; exit } }' "$f"
}
printf 'case\tid\tresult\tsection\tat\tbytes\tnote\n'
n=0
while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in ""|\#*) continue ;; esac
    case "$(printf '%s' "$line" | tr -d ' \t')" in ""|\#*) continue ;; esac
    # a tab is IFS whitespace, so two tabs would fold into one: split on a non-blank separator
    IFS=$'\037' read -r id phrase note words <<EOF_CASE
$(printf '%s' "$line" | tr '\t' '\037')
EOF_CASE
    n=$((n + 1))
    declare -a args=("$TASKS_DIR" "$PREFIX" "$id")
    [ -z "${words:-}" ] || args=("${args[@]}" --words "$words")
    if bash "$HERE/context-gather.sh" "${args[@]}" ${PASS[@]+"${PASS[@]}"} > "$OUT" 2>&1; then
        bytes="$(wc -c < "$OUT" | tr -d ' ')"
        # the last section heading before the first line holding the phrase; a linked row names its link
        # not shown, but pointed to: a pointer row names the file and a line whose quote holds the phrase
        sec="$(P="$phrase" R="$PROJ" awk "$AWK_HAS"'
            BEGIN { p = ENVIRON["P"] }
            /^== / { h = $0; next }
            h ~ /^== more of the user/ && match($0, /: lines? [0-9]/) { np++; PR[np] = $0; next }
            index($0, p) {
                if (h ~ /linked/) { l = $0; s = "linked"
                    if (match(l, /\([^()]*\)[ \t]*$/)) s = s " " substr(l, RSTART, RLENGTH); sub(/[ \t]+\)$/, ")", s) }
                else if (h ~ /the user.s words/) s = "words"
                else if (h ~ /^== related/) s = "related"
                else if (h ~ /^== dependencies/) s = "deps"
                else if (h ~ /^== rules/) s = "docs"
                else s = "head"
                at = "-"; if (match($0, /^[^ \t:]+:[0-9]+:/)) at = substr($0, 1, RLENGTH - 1)
                print s "\t" at; done = 1; exit
            }
            END { if (done) exit
                for (i = 1; i <= np; i++) {
                    # a row is <file>: lines a, b   (label)[; lines c, d   (label)]: each part has its own label
                    r = PR[i]; f = substr(r, 1, index(r, ": line") - 1); rest = substr(r, length(f) + 3)
                    delete TXT; n = 0
                    while ((getline l < (ENVIRON["R"] "/" f)) > 0) TXT[++n] = l
                    close(ENVIRON["R"] "/" f)
                    np2 = split(rest, PT, /\); /)
                    for (w = 0; w <= 3; w += 3)           # a line holding the phrase itself first, then a wrapped one
                    for (q = 1; q <= np2; q++) {
                        lab = PT[q]; sub(/^[^(]*\(/, "", lab); sub(/\)[ \t]*$/, "", lab)
                        t = PT[q]; sub(/^lines? /, "", t); sub(/ +\(.*$/, "", t)
                        m = split(t, L, /, /)
                        for (k = 1; k <= m; k++) { ln = L[k] + 0
                            if (ln >= 1 && has(TXT, ln, w, p)) { print "pointer (" lab ")\t" f ":" ln; exit } } }
                }
            }' "$OUT")"
        case "$sec" in
            "")       at="$(own_at "$id" "$phrase")"
                      if [ -n "$at" ]; then res=own; sec="own	$at"; else res=MISSED; sec="-	-"; fi ;;
            pointer*) res=pointed ;;
            *)        res=found ;;
        esac
    else
        res=error; bytes=0; sec="$(head -1 "$OUT" | tr '\t' ' ')	-"
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$n" "$id" "$res" "$sec" "$bytes" "${note:-}"
done < "$CASES" | tee "$OUT.run"

awk -F'\t' '{ m++; if ($3 == "pointed") pt++; if ($3 == "own") ow++; if ($3 == "found") { f++; b = $6 + 0; if (!lo || b < lo) lo = b; if (b > hi) hi = b } }
            END { printf "found %d of %d", f, m; if (pt) printf "; pointed %d", pt; if (ow) printf "; own %d", ow; if (f) printf "; bytes %d-%d", lo, hi; print "" }' "$OUT.run"

if [ -n "$BASE" ]; then
    # a case is lost when it is reached less well than before: found, then pointed, then missed
    awk -F'\t' 'function rank(r) { return r == "found" ? 2 : (r == "pointed" ? 1 : 0) }
        $1 !~ /^[0-9]+$/ { next }
        NR == FNR { was[$1 SUBSEP ($2 "")] = rank($3); next }
        { k = $1 SUBSEP ($2 ""); old = (k in was) ? was[k] : 0; now = rank($3)
          if (now < old) { nl++; lost = lost " " $1 " " $2 }
          if (now > old) { ng++; gained = gained " " $1 " " $2 } }
        END { if (nl + ng == 0) { print "against the baseline: lost 0, gained 0"; exit }
              printf "against the baseline: lost %d", nl; if (nl) printf ":%s", lost
              printf "; gained %d", ng; if (ng) printf ":%s", gained; print "" }' "$BASE" "$OUT.run"
fi
