#!/usr/bin/env bash
# context-gather.sh — what the register and the docs already say about a task or a topic, as a short
# extract with file:line, for the workflow's `context` step (PLUG-190). Read-only; every param is data.
#
# Usage: context-gather.sh <tasksDir> <prefix> <id|topic> [options]
#   <id|topic>        a task id or number (its title and tags give the words), or free text (its words)
#   --words "w1 w2"   search for these words instead (the way to narrow a cut extract)
#   --docs DIR        a docs folder to read rules from (repeatable; default: <project>/docs when it exists)
#   --marker ERE      what marks the user's own words, matched against the lowercased line (repeatable;
#                     replaces the defaults: «…», "the user said / asked / decided / wrote", "agreed with the user",
#                     "the user:", "the user, verbatim:", "(the user, <date>)")
#   --common PCT      a word in the titles or tags of more than PCT% of the tasks (a plugin or product name)
#                     says little about this task: all such words together count as one word, and are named
#                     (default 15; 100 counts every word; only in a register of 10 tasks or more, never for
#                     words given by --words). Two of them alone no longer make a match.
#                     Titles and tags, not whole files: every file carries the workflow table, whose words
#                     would all count as common.
#   --max N           hits per section (default 12)
#   --budget BYTES    the whole extract (default 12000, about 3k tokens)
#
# Sections: the user's words (newest task first), related tasks (rejected ones flagged: a rejection is a
# decision), dependencies (with status; another tracker's id is "state unknown", never guessed), rules in
# the docs. A hit is a line holding at least one of the words. Nothing is dropped silently: a full section
# says how many more hits it had, and a cut extract says so, both with a narrower --words to try.
set -euo pipefail

TASKS_DIR="${1:?Usage: context-gather.sh <tasksDir> <prefix> <id|topic> [options]}"
PREFIX="${2:?}"
REF="${3:?}"
shift 3
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

usage_err() { echo "ERROR: $1" >&2; exit 2; }
WORDS="" MAX=12 BUDGET=12000 MARKERS="" DOCS="" COMMON=15
while [ $# -gt 0 ]; do
    case "$1" in
        --words)  [ -n "${2:-}" ] || usage_err "--words takes the words"; WORDS="$2"; shift 2 ;;
        --docs)   [ -n "${2:-}" ] || usage_err "--docs takes a folder"; DOCS="${DOCS}${2}
"; shift 2 ;;
        --marker) [ -n "${2:-}" ] || usage_err "--marker takes an extended regular expression"
                  printf 'x\n' | M="$2" awk '{ n = ($0 ~ ENVIRON["M"]) }' >/dev/null 2>&1 \
                      || usage_err "--marker is not a valid extended regular expression: $2"
                  MARKERS="${MARKERS}${2}
"; shift 2 ;;
        --common) case "${2:-}" in ""|*[!0-9]*) usage_err "--common takes a percentage" ;; esac; COMMON="$2"; shift 2 ;;
        --max)    case "${2:-}" in ""|*[!0-9]*) usage_err "--max takes a number" ;; esac; MAX="$2"; shift 2 ;;
        --budget) case "${2:-}" in ""|*[!0-9]*) usage_err "--budget takes a number of bytes" ;; esac; BUDGET="$2"; shift 2 ;;
        *) usage_err "unknown option: $1" ;;
    esac
done
[ -d "$TASKS_DIR" ] || usage_err "no tasks folder: $TASKS_DIR"

# Paths print relative to the project: the git top level of the tasks folder, else its parent.
PROJ="$(git -C "$TASKS_DIR" rev-parse --show-toplevel 2>/dev/null || (cd "$TASKS_DIR/.." && pwd))"
[ -n "$DOCS" ] || { [ -d "$PROJ/docs" ] && DOCS="$PROJ/docs
"; } || true

W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT

SELF=""
if id="$(task_canonical_id "$PREFIX" "$REF" 2>/dev/null)" && [ -f "$TASKS_DIR/$id.md" ]; then SELF="$id"; fi

"$SCRIPT_DIR/read-tasks.sh" "$TASKS_DIR" "$PREFIX" --all --records > "$W/rec" 2>/dev/null || true
for f in "$TASKS_DIR"/"$PREFIX"-*.md; do [ -f "$f" ] && printf '%s\n' "$f"; done > "$W/tasks"
: > "$W/docs"
printf '%s' "$DOCS" | while IFS= read -r d; do
    [ -n "$d" ] && [ -d "$d" ] && find "$d" -type f -name '*.md' 2>/dev/null
done | csort > "$W/docs"
if [ -n "$MARKERS" ]; then printf '%s' "$MARKERS" > "$W/markers"
else printf '%s\n' '«' 'the user[^.]{0,40}(said|says|asked|wrote|decided|answered)' 'agreed with the user' \
    'the user, 20[0-9][0-9]-' 'user\x27s (words|call|decision)' 'the user(, verbatim)?:' > "$W/markers"; fi
printf '%s\n' "$WORDS" > "$W/words"

LC_ALL=C awk -F'\t' -v self="$SELF" -v ref="$REF" -v pfx="$PREFIX" -v proj="$PROJ/" -v max="$MAX" -v common="$COMMON" \
    -v budget="$BUDGET" -v tdir="$TASKS_DIR" -v wf="$W/words" -v mf="$W/markers" -v tf="$W/tasks" \
    -v df="$W/docs" "$_TASK_TEXT_AWK"'
function rel(p) { return (index(p, proj) == 1) ? substr(p, length(proj) + 1) : p }
function num(id,  n) { n = id; sub(/.*-/, "", n); return n + 0 }
# fold <s> -> lowercase: ASCII by tolower, and the Cyrillic capitals (Russian, Ukrainian) by byte pairs, since
# under LC_ALL=C tolower leaves them alone and a Ukrainian title would never match its own text
function fold(s,  k, i) {
    s = tolower(s)
    if (index(s, D0) == 0 && index(s, D2) == 0) return s
    for (k = 1; k <= NUP; k++) while ((i = index(s, UP[k])) > 0) s = substr(s, 1, i - 1) LO[k] substr(s, i + 2)
    return s
}
# bare <list> -> a frontmatter list as space-separated items. One gsub per character: busybox reads an
# escaped bracket inside a bracket expression differently from the other awks.
function bare(s) { gsub(/\[/, " ", s); gsub(/\]/, " ", s); gsub(/"/, " ", s); gsub(/,/, " ", s); return s }
# chars <s> -> its length in characters: bytes that are not UTF-8 continuation bytes (no regex bracket: musl)
function chars(s,  i, n, c) { n = 0; for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c < "\200" || c > "\277") n++ }; return n }
# words <text> -> fill TW[1..NW] with the distinct topic words of <text>
function words(s,  a, n, k, w) {
    # [:punct:] and [:space:] are ASCII under LC_ALL=C, so a UTF-8 letter stays inside its word (and no raw
    # byte sits in a regex bracket, which musl rejects)
    s = fold(s); gsub(/[[:punct:][:space:]]+/, " ", s); n = split(s, a, " ")
    for (k = 1; k <= n && NW < 8; k++) { w = a[k]
        if (chars(w) < 4 || (w in STOP) || (w in HAVE) || w ~ /^[0-9]+$/) continue
        HAVE[w] = 1; TW[++NW] = w }
}
# mark_common -> CM[k] = 1 for each word in the titles or tags of more than common% of the tasks, named in
# COMMON_W; hits() counts all of them as one word. A register under 10 tasks is too small to tell, and
# when every word is common none is marked.
function mark_common(  id, t, k, n, nt, FD) {
    nt = 0; for (id in TI) nt++
    if (nt < 10 || NW == 0) return
    for (id in TI) { t = fold(TI[id] " " bare(TG[id])); for (k = 1; k <= NW; k++) if (index(t, TW[k])) FD[k]++ }
    n = 0; for (k = 1; k <= NW; k++) if (FD[k] * 100 > common * nt) n++
    if (n == NW) return
    for (k = 1; k <= NW; k++) if (FD[k] * 100 > common * nt) { CM[k] = 1; COMMON_W = COMMON_W " " TW[k] }
    NCM = n
}
# hits <lowered line> -> how many topic words it holds
function hits(l,  k, c, cm) { c = 0; cm = 0
    for (k = 1; k <= NW; k++) if (index(l, TW[k])) { if (k in CM) cm = 1; else c++ }
    return c + cm }
function out(s) {
    if (cutoff) return
    if (used + length(s) + 1 > budget + 0) { cutoff = 1; return }
    print s; used += length(s) + 1
}
# section <title> <n> <arrays K (keys) R (rows)> -> sorted by key, highest first; at most max shown
function section(title, n,   i, j, t, tk, shown) {
    for (i = 2; i <= n; i++) { t = R[i]; tk = K[i]; j = i - 1
        while (j >= 1 && K[j] < tk) { R[j+1] = R[j]; K[j+1] = K[j]; j-- }
        R[j+1] = t; K[j+1] = tk }
    shown = (n < max + 0) ? n : max + 0
    out("== " title (n > shown ? " (" shown " of " n ")" : ""))
    if (n == 0) out("none found")
    for (i = 1; i <= shown; i++) out(R[i])
    if (n > shown) out("… " (n - shown) " more; narrow it: --words \"" narrow() "\"")
    out(""); delete R; delete K
}
# narrow -> the words without the common ones, else without the most frequent one, as a suggestion
function narrow(  k, s, top) {
    if (NCM > 0) { s = ""; for (k = 1; k <= NW; k++) if (!(k in CM)) s = s (s == "" ? "" : " ") TW[k]; return s }
    top = 1; for (k = 2; k <= NW; k++) if (DF[TW[k]] > DF[TW[top]]) top = k
    s = ""; for (k = 1; k <= NW; k++) if (k != top || NW == 1) s = s (s == "" ? "" : " ") TW[k]
    return s
}
# marked <lowered line> -> 1 when it holds a marker of the words of the user
function marked(low,  k) { for (k = 1; k <= nm; k++) if (low ~ MK[k]) return 1; return 0 }
# cont <line> -> 1 when it continues the line above: not blank, not a heading, list item, table row or new quote
function cont(l) { return l ~ /[^ \t]/ && l !~ /^[ \t]*(#|[-*+] |[0-9]+\. |\|)/ && !marked(fold(l)) }
# said <lowered unit> -> letters said beside the marker: the unit without its marker, dates and "verbatim"
function said(low,  k, t) {
    t = low
    for (k = 1; k <= nm; k++) if (match(t, MK[k])) { t = substr(t, 1, RSTART - 1) " " substr(t, RSTART + RLENGTH); break }
    gsub(/the user|verbatim|per |[0-9]+/, " ", t); gsub(/[^a-z\200-\377]+/, "", t)
    return length(t)
}
# linked -> the words of the user in the tasks linked to self, which need no shared word: related, deps (field or a
# dependency line), the epic, tasks that mention self, then same-epic siblings; the newest three per task. Measured
# (PLUG-195): ranking by shared words or capping a mentioning task lost more binding lines than it removed noise,
# since what binds a quote to a task is its meaning, not its words.
function linked(  t, m, a, k, id, i, n, per) {
    t = bare(RL[self]); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] != "" && !(a[k] in LK)) { LK[a[k]] = "related"; LW[a[k]] = 4 }
    t = bare(DP[self]); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] != "" && !(a[k] in LK)) { LK[a[k]] = "deps"; LW[a[k]] = 4 }
    for (id in DSEEN) if (!(id in LK) && (id in TI)) { LK[id] = "deps"; LW[id] = 4 }
    if (EP[self] != "") for (id in EN) if (EN[id] == EP[self] && !(id in LK)) { LK[id] = "epic"; LW[id] = 4 }
    for (id in MENT) if (!(id in LK)) { LK[id] = "mentions " self; LW[id] = 3 }
    if (EP[self] != "") for (id in EP) if (id != self && EP[id] == EP[self] && !(id in LK)) { LK[id] = "same epic"; LW[id] = 1 }
    n = 0
    for (i = na; i >= 1; i--) {                   # newest first within a task: the later line
        id = AI[i]; if (id == "" || !(id in LK) || ++per[id] > 3) continue
        n++; R[n] = AF[i] ":" AL[i] ": " cut(AU[i], 280) "   (" LK[id] ")"; K[n] = LW[id] * 1000000000 + num(id) * 10000 + AL[i]
    }
    section("the user'"'"'s words in linked tasks (no shared word needed)", n)
}
BEGIN {
    split("this that with from into when what which have does then than only also each must should will " \
          "about after before over under make makes made more most some such their them they your task tasks " \
          "plugin plugins file files that there where were been being would could user users user\047s said asked", sw, " ")
    for (k in sw) STOP[sw[k]] = 1
    D0 = sprintf("%c", 208); D2 = sprintf("%c", 210)
    for (k = 0; k < 32; k++) { NUP++; UP[NUP] = sprintf("%c%c", 208, 144 + k)    # А..Я
        LO[NUP] = (k < 16) ? sprintf("%c%c", 208, 176 + k) : sprintf("%c%c", 209, 128 + k - 16) }
    split("129 145 132 148 134 150 135 151 142 158", e, " ")                       # Ё Є І Ї Ў
    for (k = 1; k < 10; k += 2) { NUP++; UP[NUP] = sprintf("%c%c", 208, e[k]); LO[NUP] = sprintf("%c%c", 209, e[k + 1]) }
    NUP++; UP[NUP] = sprintf("%c%c", 210, 144); LO[NUP] = sprintf("%c%c", 210, 145)  # Ґ
    nm = 0; while ((getline l < mf) > 0) if (l != "") MK[++nm] = l
    while ((getline l < tf) > 0) TF[++ntf] = l
    while ((getline l < df) > 0) DFILE[++ndf] = l
    getline given < wf
}
{ if ($2 == "title") TI[$1] = $3; else if ($2 == "status") ST[$1] = $3; else if ($2 == "tags") TG[$1] = $3
  else if ($2 == "epic") EP[$1] = $3; else if ($2 == "deps" || $2 == "depends-on") DP[$1] = DP[$1] " " $3
  else if ($2 == "epic-name") EN[$1] = $3; else if ($2 == "related") RL[$1] = RL[$1] " " $3 }
END {
    if (given != "") words(given)
    else if (self != "") { words(TI[self]); words(bare(TG[self])) }
    else words(ref)
    if (given == "") mark_common()
    head = (self != "") ? "context for " self ": \"" TI[self] "\" [" ST[self] "]" (EP[self] != "" ? " epic=" EP[self] : "") \
                        : "context for the topic \"" ref "\""
    out(head); s = ""; for (k = 1; k <= NW; k++) if (!(k in CM)) s = s " " TW[k]
    out("words:" (s == "" ? " (none: give --words)" : s))
    if (COMMON_W != "") out("common, together one word:" COMMON_W " (--words to choose the words)")
    out("")
    if (NW == 0) exit
    need = (NW - NCM + (NCM > 0) >= 4) ? 2 : 1  # a long word list: one shared word is noise (the common ones count as one)
    if (self != "") { t = bare(TG[self]); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] != "") MYTAG[a[k]] = 1 }

    # one pass over the task files: quotes, mentions of self, dependency lines in self. A quote is its marker
    # line plus the lines that continue it (cont), so words on the next line of a wrapped quote count. The task
    # itself gives no quotes: its reader has it open, and its own lines pushed the binding quotes out (PLUG-195).
    nq = 0; na = 0
    for (i = 1; i <= ntf; i++) {
        f = TF[i]; id = f; sub(/.*\//, "", id); sub(/\.md$/, "", id); ln = 0; fm = 0; nb = 0
        while ((getline l < f) > 0) {
            ln++
            if (ln == 1 && l == "---") { fm = 1; continue }
            if (fm) { if (l == "---") fm = 0; continue }
            nb++; BL[nb] = l; BN[nb] = ln
        }
        close(f)
        for (b = 1; b <= nb; b++) {
            l = BL[b]; ln = BN[b]; low = fold(l)
            for (k = 1; k <= NW; k++) if (index(low, TW[k])) DF[TW[k]]++
            if (self != "" && id != self && index(l, self)) MENT[id] = 1
            if (id == self && low ~ /depend|block|wait|needs|after|until/) {
                t = l
                while (match(t, /[A-Z][A-Z0-9]*-[0-9]+/)) {
                    r = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
                    if (r != self && !(r in DSEEN)) { DSEEN[r] = 1; DL[r] = rel(f) ":" ln }
                }
            }
            if (id == self || (i, b) in USED || !marked(low) || l ~ /^[ \t]*#/ || l ~ /^[ \t]*[-*+] +[A-Z][A-Z0-9]*-[0-9]+/) continue
            u = l; c = b + 1
            t = l; sub(/[ \t*_]+$/, "", t)                 # "The user, <date> (verbatim):" and the quote after a blank line
            if (t ~ /:$/ && c < nb && BL[c] !~ /[^ \t]/) c++
            if (t ~ /:$/ && c <= nb && BL[c] ~ /[^ \t]/ && BL[c] !~ /^[ \t]*#/) {   # what follows the colon is the quote
                USED[i, c] = 1; t = BL[c]; sub(/^[ \t]+/, "", t); u = u " " t; c++ }
            for (ce = c; ce <= nb && ce <= c + 2 && cont(BL[ce]); ce++) { t = BL[ce]; sub(/^[ \t]+/, "", t); u = u " " t }
            if (said(fold(u)) < 8) continue                 # a marker with nothing said after it
            na++; AI[na] = id; AU[na] = u; AL[na] = ln; AF[na] = rel(f); AH[na] = hits(fold(u))
            t = fold(u); gsub(/[^a-z\200-\377]+/, "", t); AN[na] = t
            if (!((t, id) in NSEEN)) { NSEEN[t, id] = 1; NCOUNT[t]++ }
        }
    }
    # a line found in three tasks or more is a template ("The verdict below, in the words of the user"), not a quote
    nq = 0
    for (i = 1; i <= na; i++) {
        if (NCOUNT[AN[i]] >= 3) { AI[i] = ""; continue }
        if (AH[i] >= need) { nq++; R[nq] = AF[i] ":" AL[i] ": " cut(AU[i], 200); K[nq] = AH[i] * 100000000 + num(AI[i]) * 10000 - AL[i]; AI[i] = "" }
    }
    section("the user'"'"'s words (most words first, then newest)", nq)
    if (self != "") linked()

    n = 0
    for (id in TI) {
        if (id == self) continue
        t = fold(TI[id] " " TG[id]); h = hits(t)
        tg = 0; t = bare(TG[id]); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] in MYTAG) tg = 1
        if (!(id in MENT) && h < need && !(tg && h >= 1)) continue
        n++; R[n] = sprintf("%-9s %-11s %s", id, (ST[id] == "rejected" ? "REJECTED" : ST[id]), cut(TI[id], 120)) \
              ((id in MENT) ? "   (mentions " self ")" : "") (ST[id] == "rejected" ? "   — a rejection is a decision: read why" : "")
        K[n] = (h + tg) * 100000 + ((id in MENT) ? 50000 : 0) + num(id)
    }
    section("related tasks", n)

    n = 0
    if (self != "") {
        t = bare(DP[self]); m = split(t, a, " ")
        for (k = 1; k <= m; k++) if (a[k] != "" && !(a[k] in DSEEN)) { DSEEN[a[k]] = 1; DL[a[k]] = "deps:" }
        for (r in DSEEN) {
            if (r in TI) row = sprintf("%-9s %-11s %s", r, ST[r], cut(TI[r], 120))
            else if (index(r, pfx "-") == 1) row = sprintf("%-9s %-11s", r, "no such task")
            else row = sprintf("%-9s %-11s", r, "another tracker: state unknown, do not guess")
            n++; R[n] = row "   (" DL[r] ")"; K[n] = -n
        }
    }
    section("dependencies", n)

    n = 0
    for (i = 1; i <= ndf; i++) {
        f = DFILE[i]; ln = 0
        while ((getline l < f) > 0) {
            ln++; low = fold(l)
            if (low !~ /(^|[^a-z])(must|never|always|do not|don.t|only|rule|decided)([^a-z]|$)/) continue
            h = hits(low); if (h < need) continue
            n++; R[n] = rel(f) ":" ln ": " cut(l, 200); K[n] = h * 100000 - n
        }
        close(f)
    }
    section("rules in the docs", n)
    if (cutoff) print "… extract cut at " budget " bytes; narrow it: --words \"" narrow() "\" (or --budget)"
}' "$W/rec"
