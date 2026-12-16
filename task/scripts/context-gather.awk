# context-gather.awk — the extract of context-gather.sh (PLUG-190), run by it; never on its own.
# Input: the records of read-tasks.sh --records (id TAB key TAB value). The files it reads and its settings come
# as -v variables, set by context-gather.sh: self ref pfx proj max common budget tdir wf mf tf df rf uf.
# Run under LC_ALL=C, after lib.sh's _TASK_TEXT_AWK (esc, cut): lengths and cuts are in bytes on every awk.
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
    for (k = 1; k <= n && NW < MAX_WORDS; k++) { w = a[k]
        if (chars(w) < MIN_WORD || (w in STOP) || (w in HAVE) || w ~ /^[0-9]+$/) continue
        HAVE[w] = 1; TW[++NW] = w }
}
# mark_common -> CM[k] = 1 for each word in the titles or tags of more than common% of the tasks, named in
# COMMON_W; hits() counts all of them as one word. A register under 10 tasks is too small to tell, and
# when every word is common none is marked.
function mark_common(  id, t, k, n, nt, FD) {
    nt = 0; for (id in TI) nt++
    if (nt < COMMON_MIN_TASKS || NW == 0) return
    for (id in TI) { t = fold(TI[id] " " bare(TG[id] "")); for (k = 1; k <= NW; k++) if (index(t, TW[k])) FD[k]++ }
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
    for (i = 1; i <= shown; i++) { out(R[i]); if (!cutoff) SH[R[i]] = 1 }   # what was printed, whole or cut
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
# isuser <lowered line> -> 1 when it names the user: the English words, or the words of the project (PLUG-202)
function isuser(low,  k) { if (low ~ USER_RE) return 1; for (k = 1; k <= nxu; k++) if (low ~ XU[k]) return 1; return 0 }
# isrule <lowered line> -> 1 when it holds a rule word: the English ones, or the words of the project (PLUG-202)
function isrule(low,  k) { if (low ~ RULE_RE) return 1; for (k = 1; k <= nxr; k++) if (low ~ XR[k]) return 1; return 0 }
# marked <lowered line> -> 1 when it holds a marker of the words of the user
function marked(low) { return mat(low) > 0 }
# mat <lowered line> -> where the earliest marker starts, 0 for none. A negated one ("the user, not decided here",
# "the user never said") marks nothing: the user is not speaking (PLUG-200)
function mat(low,  k, m, p) {
    p = 0
    for (k = 1; k <= nm; k++) if (match(low, MK[k]) && (p == 0 || RSTART < p)) { m = substr(low, RSTART, RLENGTH)
        if (m !~ /(^|[^a-z])(not|never|n't)([^a-z]|$)/ && !index(m, "n\342\200\231t")) p = RSTART }
    return p
}
# label <line> -> what is left of the line after a leading bold label: a bold span ending in a colon, or one
# followed only by a parenthesis ("**The Scene Edge** (the user, 2026-10-18)"). The label names a thing or says
# who speaks; the words, if any, come after it. Not a label: the whole line, as given (PLUG-200)
function label(l,  t, r) {
    if (!match(l, /^[ \t]*\*\*[^*]+\*\*/)) return l
    t = substr(l, RSTART, RLENGTH); r = substr(l, RSTART + RLENGTH)
    if (t ~ /:[ \t]*\*\*$/ || r ~ /^[ \t]*\([^)]*\)[ \t]*:?[ \t]*$/) { sub(/^[ \t]*\([^)]*\)[ \t]*:?/, "", r); return r }
    return l
}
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
# dependency line), the epic; the sub-tasks of an epic, tasks self names, tasks that mention self; then same-epic
# siblings; the newest three per task. Measured
# (PLUG-195): ranking by shared words or capping a mentioning task lost more binding lines than it removed noise,
# since what binds a quote to a task is its meaning, not its words.
function linked(  t, m, a, k, id, i, n, per) {
    t = bare(RL[self] ""); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] != "" && !(a[k] in LK)) { LK[a[k]] = "related"; LW[a[k]] = W_DIRECT }
    t = bare(DP[self] ""); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] != "" && !(a[k] in LK)) { LK[a[k]] = "deps"; LW[a[k]] = W_DIRECT }
    for (id in DSEEN) if (!(id in LK) && (id in TI)) { LK[id] = "deps"; LW[id] = W_DIRECT }
    if (EP[self] != "") for (id in EN) if ((EN[id] == EP[self] || id == EP[self]) && !(id in LK)) { LK[id] = "epic"; LW[id] = W_DIRECT }
    if (EN[self] != "") for (id in EP) if ((EP[id] == EN[self] || EP[id] == self) && !(id in LK)) { LK[id] = "sub-task"; LW[id] = W_NEAR }
    for (id in NAMED) if (!(id in LK) && (id in TI)) { LK[id] = "named here"; LW[id] = W_NEAR }
    # a hub names many tasks: a plan or an index. That it names this one says little, so it weighs as a sibling
    for (id in MENT) if (!(id in LK)) { if (hub(id)) { LK[id] = "a hub naming " NID[id] " tasks mentions " self; LW[id] = W_SIBLING }
                                         else { LK[id] = "mentions " self; LW[id] = W_NEAR } }
    if (EP[self] != "") for (id in EP) if (id != self && EP[id] == EP[self] && !(id in LK)) { LK[id] = "same epic"; LW[id] = W_SIBLING }
    # rows past the newest three of a task, or past the cap, are not dropped: they become pointers (PLUG-201)
    n = 0
    for (i = na; i >= 1; i--) {                   # newest first within a task: the later line
        id = AI[i]; if (id == "" || !(id in LK)) continue
        if (i in TPL) { pointer(AF[i], AL[i], LK[id], LW[id] * 1000000000 + num(id)); continue }
        if (++per[id] > PER_TASK) { pointer(AF[i], AL[i], LK[id], LW[id] * 1000000000 + num(id)); continue }
        n++; CR[n] = AF[i] ":" AL[i] ": " cut(AU[i], LINKED_CUT) "   (" LK[id] ")"; CK[n] = LW[id] * 1000000000 + num(id) * 10000 + AL[i]
        CF[n] = AF[i]; CL[n] = AL[i]; CW[n] = LW[id] * 1000000000 + num(id); CN[n] = LK[id]
    }
    for (i = 2; i <= n; i++) { j = i                # the cap keeps the best rows; the rest point
        while (j > 1 && CK[j - 1] < CK[j]) { cswap(j); j-- } }
    shown = (n < max + 0) ? n : max + 0
    for (i = shown + 1; i <= n; i++) pointer(CF[i], CL[i], CN[i], CW[i])
    for (i = 1; i <= shown; i++) { R[i] = CR[i]; K[i] = CK[i] }
    delete CR; delete CK; delete CF; delete CL; delete CW; delete CN
    section("the user's words in linked tasks (no shared word needed)", shown)
}
# stem <lowered line> <lowered unit> <id> -> the opening of the line up to the end of the clause its marker is in,
# when it says more than the marker. The same opening in TEMPLATE_TASKS tasks is boilerplate ("Closed at the
# user's review: …"), and the line is a quote only if the user's words follow it: a marker or a quoted span (PLUG-200)
function stem(low, ul,  p, e, s, t, r) {
    if ((p = mat(low)) == 0) return
    if (!match(substr(low, p), /[.:;]/)) return
    e = p + RSTART - 1; s = substr(low, 1, e)
    if (said(s) < SAID_MIN) return                         # "the user said:" opens every quote; it is no boilerplate
    t = s; gsub(/[^a-z\200-\377]+/, "", t); r = substr(ul, e + 1)
    AS[na] = t; AR[na] = (marked(r) || index(r, "\"") || index(r, "«") || index(r, "“"))
    if (!((t, id) in SSEEN)) { SSEEN[t, id] = 1; SCOUNT[t]++ }
}
# hub <id> -> 1 when the task names as many tasks as the top HUB_PCT % of the register, and HUB_MIN or more (PLUG-200)
function hub(id) { return HUB_AT > 0 && NID[id] + 0 >= HUB_AT }
# hub_at -> HUB_AT, the count of named tasks that makes a hub here: one register's hub names 61 tasks, another's 9
function hub_at(  id, v, nt, top, k, c) {
    nt = 0; top = 0; for (id in TI) { nt++; v = NID[id] + 0; HC[v]++; if (v > top) top = v }
    if (nt < COMMON_MIN_TASKS) return
    k = int((nt * HUB_PCT + 99) / 100); c = 0
    for (v = top; v >= HUB_MIN; v--) { c += HC[v] + 0; if (c >= k) { HUB_AT = v; return } }
    if (c > 0) HUB_AT = HUB_MIN
}
function cswap(j,  t) {
    t = CR[j]; CR[j] = CR[j-1]; CR[j-1] = t; t = CK[j]; CK[j] = CK[j-1]; CK[j-1] = t
    t = CF[j]; CF[j] = CF[j-1]; CF[j-1] = t; t = CL[j]; CL[j] = CL[j-1]; CL[j-1] = t
    t = CW[j]; CW[j] = CW[j-1]; CW[j-1] = t; t = CN[j]; CN[j] = CN[j-1]; CN[j-1] = t
}
# pointer <file> <line> <label> <weight> -> remember a line of the words of the user to open; a row per file and label
function pointer(f, ln, lab, w,  k) {
    k = f "\t" lab
    if (!(k in PL)) { npf++; PF[npf] = k; PN[k] = f; PL[k] = ""; PB[k] = lab; PW[k] = w }
    PL[k] = (PL[k] == "") ? ln : ln SUBSEP PL[k]
}
# dcand <file> <line> <label> <weight> -> a docs line to point to, once the rules section shows what it printed
function dcand(f, ln, lab, w) { nd++; DCF[nd] = f; DCL[nd] = ln; DCB[nd] = lab; DCW[nd] = w }
# pointers -> the section of pointer rows: the file, its line numbers (oldest first), the link
function pointers(  i, f, m, a, k, s, n, mx, mc, b0, t, j, RN) {
    n = 0
    for (i = 1; i <= npf; i++) {
        f = PF[i]; m = split(PL[f], a, SUBSEP); s = ""
        for (k = 2; k <= m; k++) { t = a[k]; j = k - 1          # in file order: lines come from two cuts
            while (j >= 1 && a[j] + 0 > t + 0) { a[j + 1] = a[j]; j-- }; a[j + 1] = t }
        for (k = 1; k <= m && k <= ROW_LINES; k++) s = s (k > 1 ? ", " : "") a[k]
        if (m > ROW_LINES) s = s ", … " (m - ROW_LINES) " more"
        s = "line" (m > 1 ? "s " : " ") s "   (" PB[f] ")"
        # one row per file, its parts in the order they came: a second part costs no row of the cap
        if (PN[f] in RN) { R[RN[PN[f]]] = R[RN[PN[f]]] "; " s; continue }
        n++; RN[PN[f]] = n; R[n] = PN[f] ": " s; K[n] = PW[f] * 1000 - i
    }
    mx = max; max = PTR_ROWS * max                       # a pointer row is one line: three times the rows (PLUG-201)
    # and a fifth of the budget of their own: printed last, they would be the first to go, at a few bytes a quote
    mc = cutoff; cutoff = 0; b0 = budget; budget = used + int(b0 / PTR_BUDGET)
    section("more of the user's words (open these lines)", n)
    max = mx; budget = b0; cutoff = cutoff || mc
}
# names <line> <id> -> 1 when the line names the id itself, not a longer id that starts with it
function names(l, id,  t, p, b, a) {
    t = l
    while ((p = index(t, id)) > 0) {
        b = (p > 1) ? substr(t, p - 1, 1) : ""; a = substr(t, p + length(id), 1)
        if (b !~ /[A-Za-z0-9-]/ && a !~ /[0-9]/) return 1
        t = substr(t, p + length(id))
    }
    return 0
}
# seg <path> <name> -> 1 when a folder of the path, or the file without .md, is the name
function seg(path, nm,  m, a, k) {
    m = split(path, a, "/")
    for (k = 1; k <= m; k++) if (a[k] == nm || (k == m && a[k] == nm ".md")) return 1
    return 0
}
BEGIN {
    # The tuning of the extract, in one place; each number was set by a measurement or a test named beside it.
    MAX_WORDS = 8; MIN_WORD = 4            # topic words taken, and their shortest length in characters
    LONG_LIST = 4                          # this many words or more: a hit needs two of them, one is noise
    COMMON_MIN_TASKS = 10                  # a register smaller than this is too small to tell common words (PLUG-194)
    SAID_MIN = 8                           # letters said beside a marker, or it is a marker alone (PLUG-195)
    TEMPLATE_TASKS = 3                     # a line in this many tasks is a template, not a quote (PLUG-195)
    PER_TASK = 3                           # quotes shown per linked task, newest first; the rest are pointed to
    HUB_PCT = 5; HUB_MIN = 6               # a hub: among the top 5 % by tasks named, and 6 or more; its mention weighs as a sibling (PLUG-200)
    W_DIRECT = 4; W_NEAR = 3; W_SIBLING = 1   # link weights: related, deps, epic > sub-task, named, mentions > sibling
    D_NAMES = 4; D_EPIC = 3; D_FOLDER = 2; D_LINK = 1   # a doc: names the task > its epic > in its folder > links there
    QUOTE_CUT = 200; LINKED_CUT = 280; TITLE_CUT = 120  # bytes of a quote, a linked quote (wrapped), a title
    ROW_LINES = 10                         # line numbers listed in a pointer row before "… N more"
    PTR_ROWS = 3; PTR_BUDGET = 5           # pointer rows: three times the cap, a fifth of the budget more (PLUG-201)
    # (the large multipliers in sort keys, 1000000000 and the like, pack several numbers into one key: an
    # encoding, not a tuning)
    # the words that name the user in a heading or a table header, and the rule words of a docs line (PLUG-205)
    USER_RE = "the user|user.s|users"
    RULE_RE = "(^|[^a-z])(must|never|always|do not|don.t|only|rule|decided)([^a-z]|$)"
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
    while ((getline l < rf) > 0) if (l != "") XR[++nxr] = l
    while ((getline l < uf) > 0) if (l != "") XU[++nxu] = l
    while ((getline l < tf) > 0) TF[++ntf] = l
    while ((getline l < df) > 0) DFILE[++ndf] = l
    getline given < wf
}
{ if ($2 == "title") TI[$1] = $3; else if ($2 == "status") ST[$1] = $3; else if ($2 == "tags") TG[$1] = $3
  else if ($2 == "epic") EP[$1] = $3; else if ($2 == "deps" || $2 == "depends-on") DP[$1] = DP[$1] " " $3
  else if ($2 == "epic-name") EN[$1] = $3; else if ($2 == "related") RL[$1] = RL[$1] " " $3 }
END {
    if (given != "") words(given)
    else if (self != "") { words(TI[self] ""); words(bare(TG[self] "")) }
    else words(ref)
    if (given == "") mark_common()
    head = (self != "") ? "context for " self ": \"" TI[self] "\" [" ST[self] "]" (EP[self] != "" ? " epic=" EP[self] : "") \
                        : "context for the topic \"" ref "\""
    out(head); s = ""; for (k = 1; k <= NW; k++) if (!(k in CM)) s = s " " TW[k]
    out("words:" (s == "" ? " (none: give --words)" : s))
    if (COMMON_W != "") out("common, together one word:" COMMON_W " (--words to choose the words)")
    out("")
    if (NW == 0) exit
    need = (NW - NCM + (NCM > 0) >= LONG_LIST) ? 2 : 1  # a long word list: one shared word is noise (the common ones count as one)
    if (self != "") { t = bare(TG[self] ""); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] != "") MYTAG[a[k]] = 1 }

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
            if (index(l, pfx "-")) { t = l                 # the tasks this one names, counted once each: a hub names many
                while (match(t, /[A-Z][A-Z0-9]*-[0-9]+/)) { r = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
                    if (index(r, pfx "-") == 1 && r != id && !((id, r) in IDSEEN)) { IDSEEN[id, r] = 1; NID[id]++ } } }
            if (id == self) {                         # ids named here; on a dependency line they are deps
                t = l; dl = (low ~ /depend|block|wait|needs|after|until/)
                while (match(t, /[A-Z][A-Z0-9]*-[0-9]+/)) {
                    r = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
                    if (r == self) continue
                    NAMED[r] = 1
                    if (dl && !(r in DSEEN)) { DSEEN[r] = 1; DL[r] = rel(f) ":" ln }
                }
            }
            if (id == self || (i, b) in USED || !marked(low) || l ~ /^[ \t]*#/ || l ~ /^[ \t]*[-*+] +[A-Z][A-Z0-9]*-[0-9]+/) continue
            u = l; c = b + 1
            t = l; sub(/[ \t*_]+$/, "", t)                 # "The user, <date> (verbatim):" and the quote after a blank line
            if (t ~ /:$/ && c < nb && BL[c] !~ /[^ \t]/) c++
            if (t ~ /:$/ && c <= nb && BL[c] ~ /[^ \t]/ && BL[c] !~ /^[ \t]*#/) {   # what follows the colon is the quote
                USED[i, c] = 1; t = BL[c]; sub(/^[ \t]+/, "", t); u = u " " t; c++ }
            for (ce = c; ce <= nb && ce <= c + 2 && cont(BL[ce]); ce++) { t = BL[ce]; sub(/^[ \t]+/, "", t); u = u " " t }
            v = label(l); w = (v == l) ? u : v substr(u, length(l) + 1)   # a bold label says nothing itself
            if (said(fold(w)) < SAID_MIN) continue                 # a marker with nothing said after it
            na++; AI[na] = id; AU[na] = u; AL[na] = ln; AF[na] = rel(f); AH[na] = hits(fold(u))
            t = fold(u); gsub(/[^a-z\200-\377]+/, "", t); AN[na] = t
            if (!((t, id) in NSEEN)) { NSEEN[t, id] = 1; NCOUNT[t]++ }
            stem(fold(l), fold(u), id)
        }
    }
    hub_at()
    # a line found in three tasks or more is a template ("The verdict below, in the words of the user"), not a
    # quote; but it may be a ruling copied on, so a linked task still points to it (PLUG-201)
    nq = 0
    for (i = 1; i <= na; i++) {
        if (NCOUNT[AN[i]] >= TEMPLATE_TASKS) { TPL[i] = 1; continue }
        if (AS[i] != "" && SCOUNT[AS[i]] >= TEMPLATE_TASKS && !AR[i]) { TPL[i] = 1; continue }
        if (AH[i] >= need) { nq++; R[nq] = AF[i] ":" AL[i] ": " cut(AU[i], QUOTE_CUT); K[nq] = AH[i] * 100000000 + num(AI[i]) * 10000 - AL[i]; AI[i] = "" }
    }
    section("the user's words (most words first, then newest)", nq)
    if (self != "") {                                 # the epic of this task, by id and by name, for the docs
        if (EN[self] != "") { eid = self; ename = EN[self] }
        else if (EP[self] in TI) { eid = EP[self]; ename = EN[eid] }
        else if (EP[self] != "") { ename = EP[self]; for (id in EN) if (EN[id] == ename) eid = id }
        linked()
    }

    n = 0
    for (id in TI) {
        if (id == self) continue
        t = fold(TI[id] " " TG[id]); h = hits(t)
        tg = 0; t = bare(TG[id] ""); m = split(t, a, " "); for (k = 1; k <= m; k++) if (a[k] in MYTAG) tg = 1
        if (!(id in MENT) && h < need && !(tg && h >= 1)) continue
        n++; R[n] = sprintf("%-9s %-11s %s", id, (ST[id] == "rejected" ? "REJECTED" : ST[id]), cut(TI[id], TITLE_CUT)) \
              ((id in MENT) ? "   (mentions " self ")" : "") (ST[id] == "rejected" ? "   — a rejection is a decision: read why" : "")
        K[n] = (h + tg) * 100000 + ((id in MENT) && !hub(id) ? 50000 : 0) + num(id)
    }
    section("related tasks", n)

    n = 0
    if (self != "") {
        t = bare(DP[self] ""); m = split(t, a, " ")
        for (k = 1; k <= m; k++) if (a[k] != "" && !(a[k] in DSEEN)) { DSEEN[a[k]] = 1; DL[a[k]] = "deps:" }
        for (r in DSEEN) {
            if (r in TI) row = sprintf("%-9s %-11s %s", r, ST[r], cut(TI[r], TITLE_CUT))
            else if (index(r, pfx "-") == 1) row = sprintf("%-9s %-11s", r, "no such task")
            else row = sprintf("%-9s %-11s", r, "another tracker: state unknown, do not guess")
            n++; R[n] = row "   (" DL[r] ")"; K[n] = -n
        }
    }
    section("dependencies", n)

    n = 0
    for (i = 1; i <= ndf; i++) {
        f = DFILE[i]; ln = 0; fence = 0; tab = 0; utab = 0; fm = 0; hsec = 0; dn = ""; dw = 0; nu = 0; ns = 0; ne = 0
        if (ename != "" && seg(rel(f), ename)) { dn = "in the epic's folder"; dw = D_FOLDER }
        while ((getline l < f) > 0) {
            ln++; low = fold(l)
            if (ln == 1 && l == "---") { fm = 1; continue }
            if (fm) { if (l == "---") fm = 0; continue }       # frontmatter describes the doc, it rules nothing
            # a heading that names the user owns the tables of its section ("## The answers of the user")
            if (l ~ /^#+[ \t]/) { hsec = (isuser(low) || marked(low)) }
            if (l ~ /^[ \t]*(```|~~~)/) { fence = !fence; continue }
            if (fence) continue                               # code and diagrams: no rule, no quote (PLUG-200)
            if (l ~ /^[ \t]*[-*+] +\[[^]]*\]\([^)]*\)/) continue   # a link list is an index of other docs
            # a table whose header names the user holds the words of the user in its rows (PLUG-205)
            hdr = 0
            if (l ~ /^[ \t]*\|/) { if (!tab) { utab = (hsec || isuser(low)); hdr = 1 }; tab = 1 } else { tab = 0; utab = 0 }
            if (hdr) continue
            if (l ~ /^[ \t]*\|[ \t:|-]*$/) continue                # the separator row
            # a rule word, or the words of the user: a doc is often where a ruling is written last (PLUG-205)
            h = hits(low)
            ok = (h >= need && (isrule(low) || marked(low) || utab))
            if (self != "") {                              # does the doc name this task, or its epic?
                # a line that names it is pointed to on its own row, first: in a long doc it is the one
                # to open, and the row says what it is, not what the doc is (PLUG-201)
                if (names(l, self)) { dw = D_NAMES; ns++; NS[ns] = ln; nmd = 1 }
                else if (eid != "" && names(l, eid)) { if (dw < D_EPIC) dw = D_EPIC; ne++; NE[ne] = ln; nmd = 1 }
                else { nmd = 0; if (dw < D_LINK && ename != "") { t = l
                    while (match(t, /\]\([^)]*\)/)) { if (seg(substr(t, RSTART + 2, RLENGTH - 3), ename)) { dn = "links to the epic's folder"; dw = D_LINK }
                        t = substr(t, RSTART + RLENGTH) } } }
                if (!nmd && (marked(low) || (utab && tab))) { nu++; UL[nu] = ln }
            }
            if (!ok) continue
            n++; R[n] = rel(f) ":" ln ": " cut(l, QUOTE_CUT); K[n] = h * 100000 - n
            ROWOF[rel(f) SUBSEP ln] = R[n]; if (cut(l, QUOTE_CUT) != l) TRC[rel(f) SUBSEP ln] = 1
        }
        close(f)
        # a doc naming the task keeps its lines naming the epic among its other quotes; both rows rank as
        # the doc did before the split, or the quotes of a long doc fall past the cap behind its naming lines
        if (dw == D_NAMES) { dn = "in a doc naming " self; for (k = ns; k >= 1; k--) dcand(rel(f), NS[k], "these lines name " self, D_NAMES)
                       for (k = ne; k >= 1; k--) dcand(rel(f), NE[k], dn, dw) }
        else if (dw == D_EPIC) { dn = "in a doc naming the epic"; for (k = ne; k >= 1; k--) dcand(rel(f), NE[k], "these lines name the epic", D_EPIC) }
        if (dw) for (k = nu; k >= 1; k--) dcand(rel(f), UL[k], dn, dw)
    }
    section("rules in the docs", n)
    # a docs line is pointed to unless the rules section printed it whole: past its cap, or cut short, it was not read
    for (k = 1; k <= nd; k++) { t = DCF[k] SUBSEP DCL[k]
        if (!((t in ROWOF) && (ROWOF[t] in SH)) || (t in TRC)) pointer(DCF[k], DCL[k], DCB[k], DCW[k]) }
    if (self != "") pointers()
    if (cutoff) print "… extract cut at " budget " bytes; narrow it: --words \"" narrow() "\" (or --budget)"
}
