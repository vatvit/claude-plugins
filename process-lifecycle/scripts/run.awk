# run.awk — the state of one run, derived from its snapshot and its log. Needs graph.awk loaded first;
# the records are those of the run's defs/, LOG is the run's run.md and KIDS a file of its child runs
# (id<TAB>state<TAB>digest, computed by process.sh). Both are read in BEGIN, so they never reach
# graph.awk's loaders.
#
#   MODE=start    ROOT=<process>   F<TAB>file<TAB>bare id<TAB>library per reachable definition, V<TAB>full id<TAB>version,
#                                  I<TAB>name per input; exit 1 if none
#   MODE=settle   what the log is missing, one typed line each (process.sh appends or creates them):
#                   S<TAB>node<TAB>condition                    a false `when` skips the node
#                   R<TAB>node<TAB>event<TAB>value              a call/map finished: done or fail
#                   C<TAB>node<TAB>child id<TAB>process<TAB>version   start a child run
#                   I<TAB>child id<TAB>input<TAB>value          one input of that child
#                   O<TAB>node<TAB>why                          a finished call/map runs again: a child run was reworked
#   MODE=state    the run's state: running | complete | failed | escalated | rework
#   MODE=summary  state<TAB>digest — how a parent's approval sees this run
#   MODE=next     what to do now
#   MODE=waits    ready steps that wait for someone or something: who<TAB>step<TAB>what
#   MODE=status   every node with its state
#   MODE=check    NODE EVENT VALUE: the value to log on stdout, or the reason it is refused (exit 1)
#   MODE=redo     NODE: refused (exit 1) when the node has nothing to redo
#   MODE=telemetry  one line per question/action with a result: run<TAB>started<TAB>process<TAB>node<TAB>
#                 level<TAB>kind<TAB>clean|rework<TAB>minutes<TAB>value — rework when it failed, was redone, or an
#                 approval above it asked for changes (an outcome other than `accepted` or its first option)
#   MODE=setcheck NAME VALUE: "same" or "new", refused (exit 1) when NAME is not an input
#   MODE=reviewcheck NAME: refused (exit 1) when NAME has no change waiting for review
#   MODE=pending  the inputs whose change waits for review, one per line
#
# VERS is a file of name<TAB>checksum for each input whose value names a file in the project. settle emits
#   V<TAB>name<TAB>checksum when it differs from the last logged version, and nothing else that round.
#
# A node's state comes only from the log: done, answered, approved, skipped are terminal; failed ends
# the run; escalated waits for a human. A `when` is evaluated once every node it needs is terminal. A
# call/map node starts its child runs when it is ready, and is done when they are all complete. A wait
# `until` is done once NOW (UTC, "YYYY-MM-DD HH:MM") has reached it; a wait `check` is run by Claude.
# A `reset` row, a changed input and a changed file version make a step and everything below it stale:
# their results stop counting and they are worked again. An input the process reviews (`review:`) makes
# nothing stale: its change waits (pend) until a `reset` or `reopen` row (the user chose where rework
# starts) or a `reviewed` row (it needs none). An approval outcome named in `rework:` is not terminal:
# the run waits for the user to redo a step above it, or to record another outcome. A finished call/map
# whose child run is running again (a redo inside it) is reopened: it keeps its child runs, and
# everything below it goes stale.

function trim(s) { sub(/^[ ]+/, "", s); sub(/[ ]+$/, "", s); return s }

BEGIN {
    fm = 0; fmdone = 0; inlog = 0
    while (MODE != "start" && (getline line < LOG) > 0) {
        if (!fmdone && line == "---") { fm = !fm; if (!fm) fmdone = 1; continue }
        if (fm) {
            if (match(line, /^[a-z]+:/)) runfm[substr(line, 1, RLENGTH - 1)] = trim(substr(line, RLENGTH + 1))
            continue
        }
        if (line ~ /^## Log/) { inlog = 1; continue }
        if (!inlog || line !~ /^\|/) continue
        split(line, c, "|")
        for (x = 2; x <= 6; x++) c[x] = trim(c[x])
        if (c[2] == "time" || c[2] ~ /^-+$/) continue
        nlog++; ltime[nlog] = c[2]; lnode[nlog] = c[3]; levent[nlog] = c[4]; lval[nlog] = c[5]
    }
    if (MODE != "start") close(LOG)
    while (KIDS != "" && (getline line < KIDS) > 0) {
        split(line, c, "\t"); kstate[c[1]] = c[2]; kdigest[c[1]] = c[3]
    }
    if (KIDS != "") close(KIDS)
    while (VERS != "" && (getline line < VERS) > 0) { split(line, c, "\t"); vers[c[1]] = c[2] }
    if (VERS != "") close(VERS)
}

function isterm(i) { return st[i] == "done" || st[i] == "answered" || st[i] == "approved" || st[i] == "skipped" }
# due(i) — a wait's until as "YYYY-MM-DD HH:MM", "" when it has none.
function due(i,   u) { u = attr[K, i, "until"]; return (u == "" || length(u) > 10) ? u : u " 00:00" }

# who(i) — who or what a ready step waits for: a person (from/by), "user", "time", "check", or "" for
# steps the session does itself (AI and script work).
function who(i,   kd, l) {
    kd = kind(K, i); l = attr[K, i, "level"]
    if (kd == "wait") return due(i) != "" ? "time" : "check"
    if (kd == "approval") return attr[K, i, "by"]
    if (kd == "question" && attr[K, i, "from"] != "") return attr[K, i, "from"]
    if (kd == "question" && l == "L0") return "user"
    return ""
}

function nest(i) { return kind(K, i) == "call" || kind(K, i) == "map" }

# open needs of i, comma-separated; "" when every node it needs is terminal (inputs are given at start).
function waiting(i,   j, d, s) {
    s = ""
    for (j = 1; j <= nd[K, i]; j++) {
        d = dep[K, i, j]
        if (d && !isterm(d)) s = s (s == "" ? "" : ", ") nid[K, d]
    }
    return s
}

# value(ref) — the value a name holds in this run: an input, or a node's answer / outcome / done note.
function value(ref) {
    if ((K SUBSEP ref) in ni) return val[ni[K, ref]]
    return (ref in inval) ? inval[ref] : ""
}

function term(t, R, O, V,   ref, r, has, a) {
    ref = R[t]; has = 0
    if ((K SUBSEP ref) in ni) {
        r = ni[K, ref]
        if (st[r] == "answered" || st[r] == "approved") { has = 1; a = val[r] }
    } else if (ref in inval) { has = 1; a = inval[ref] }
    if (O[t] == "=") return has && (a "") == (V[t] "")
    return !has || (a "") != (V[t] "")
}

function whenok(i) { return condok(attr[K, i, "when"]) }

# condok(s) — a condition over the run's answers, `and` binding tighter than `or`; true when empty.
function condok(s,   n, t, R, O, V, C, res, cur) {
    if (s == "") return 1
    n = whenterms(s, R, O, V, C)
    if (!n) return 1
    res = 0; cur = term(1, R, O, V)
    for (t = 2; t <= n; t++) {
        if (C[t] == "and") cur = cur && term(t, R, O, V)
        else { res = res || cur; cur = term(t, R, O, V) }
    }
    return res || cur
}

function onfail(i,   f) { f = attr[K, i, "on-fail"]; return f == "" ? "fail" : f }

# failnode(i, why) — a failure of node i, by its on-fail.
function failnode(i, why,   f, n) {
    fails[i]++; tfail[i]++; whyf[i] = why; f = onfail(i)
    if (st[i] == "escalated" || f == "fail") st[i] = "failed"
    else if (f == "escalate") st[i] = "escalated"
    else { n = f; sub(/^retry /, "", n); st[i] = (fails[i] > n + 0) ? "failed" : "" }
}

# uses(i, name) — 1 when node i reads the input `name`: needs it, tests it in when or default, or hands it
# to a child run (by name, or as a map's list).
function uses(i, name,   L, n, j, R, O, V, C, DV, DC, m, y, c, e) {
    n = splitlist(attr[K, i, "needs"], L)
    for (j = 1; j <= n; j++) if ((L[j] "") == name) return 1
    n = whenterms(attr[K, i, "when"], R, O, V, C)
    for (j = 1; j <= n; j++) if ((R[j] "") == name) return 1
    m = defaults(attr[K, i, "default"], DV, DC)
    for (y = 1; y <= m; y++) {
        n = whenterms(DC[y], R, O, V, C)
        for (j = 1; j <= n; j++) if ((R[j] "") == name) return 1
    }
    if (!nest(i) || !(c = runs(K, i))) return 0
    n = splitlist(pins[c], L)
    for (j = 1; j <= n; j++) if ((L[j] "") == name) return 1
    e = attr[K, i, "each"]; sub(/^.* in /, "", e)
    return (e "") == name
}

# drop(j, why) — node j's result stops counting: it is stale and worked again.
# A question's answer is kept as prev[j]: `keep` records it again, and the same answer again is no rework.
function drop(j, why) { if (st[j] == "answered") prev[j] = val[j]; st[j] = ""; val[j] = ""; fails[j] = 0; whyf[j] = ""; stale[j] = why }

# redone(j, why) — drop node j as reworked; a call/map's children are left as history (new generation).
function redone(j, why) {
    drop(j, why); nreset[j]++
    if (nk[j]) { gen[j] = (gen[j] ? gen[j] : 1) + 1; nk[j] = 0 }
}

# reset(i, why) — node i and every node below it are stale: results dropped, a call/map's children left
# as history (the next ones get a new generation). Any change waiting for review is settled: the user
# chose where rework starts.
function reset(i, why,   j, A) {
    for (j = 1; j <= nn[K]; j++) {
        if (j != i) { ancestors(K, j, A); if (!(i in A)) continue }
        redone(j, why)
    }
    split("", pend)
}

# reopen(i, why) — a finished call/map runs again with the child runs it has (one was reworked); every
# node below it is redone.
function reopen(i, why,   j, A) {
    for (j = 1; j <= nn[K]; j++) {
        if (j == i) continue
        ancestors(K, j, A)
        if (i in A) redone(j, why)
    }
    drop(i, why); split("", pend)
}

# rework(i, v) — 1 when v is an outcome approval i names in rework:, one that means another round.
function rework(i, v,   R, n, y) {
    n = splitopts(attr[K, i, "rework"], R)
    for (y = 1; y <= n; y++) if ((R[y] "") == (v "")) return 1
    return 0
}

# rekid(i) — the first child run of i that is running again (running, escalated or rework); "" when none.
function rekid(i,   j, s) {
    for (j = 1; j <= nk[i]; j++) {
        s = (kid[i, j] in kstate) ? kstate[kid[i, j]] : ""
        if (s == "running" || s == "escalated" || s == "rework") return kid[i, j]
    }
    return ""
}

# fresh(x, what) — input x has a new value or file version: a reviewed input waits, any other reworks.
function fresh(x, what) {
    if ((K SUBSEP x) in previewed) pend[x] = what
    else changed(x, what " changed")
}

# changed(name, why) — reset every node that reads the input.
function changed(name, why,   j) { for (j = 1; j <= nn[K]; j++) if (uses(j, name)) reset(j, why) }

function apply(   e, i, x) {
    for (e = 1; e <= nlog; e++) {
        x = lnode[e]
        if (levent[e] == "input") {
            if (x in inval) { if ((inval[x] "") != (lval[e] "")) { inval[x] = lval[e]; fresh(x, "input " x) } }
            else { inval[x] = lval[e]; ninput++; inorder[ninput] = x }
            continue
        }
        if (levent[e] == "version") {
            if ((x in lver) && (lver[x] "") != (lval[e] "")) fresh(x, inval[x])
            lver[x] = lval[e]; continue
        }
        if (levent[e] == "reviewed") { delete pend[x]; continue }
        if (!((K SUBSEP x) in ni)) continue
        i = ni[K, x]
        if (levent[e] == "reset") { reset(i, lval[e]); continue }
        if (levent[e] == "reopen") { reopen(i, lval[e]); continue }
        if (levent[e] == "done") { st[i] = "done"; val[i] = lval[e]; rtime[i] = ltime[e] }
        else if (levent[e] == "answer") {
            st[i] = "answered"; val[i] = lval[e]; rtime[i] = ltime[e]
            if ((i in prev) && (prev[i] "") == (lval[e] "") && nreset[i] > 0) nreset[i]--
        }
        else if (levent[e] == "approve") { st[i] = rework(i, lval[e]) ? "rework" : "approved"; val[i] = lval[e]; rtime[i] = ltime[e] }
        else if (levent[e] == "skip") st[i] = "skipped"
        else if (levent[e] == "spawn") { nk[i]++; kid[i, nk[i]] = lval[e] }
        else if (levent[e] == "fail") failnode(i, lval[e])
    }
}

function emit(s) { nout++; outl[nout] = s }

# spawn(i) — start the child runs of a ready call/map node: one for a call, one per list item for a map.
function spawn(i,   c, e, ev, el, n, items, j, m, id, x, ins, y, v) {
    if (!(c = runs(K, i))) return 0
    ev = ""; m = 1
    if (kind(K, i) == "map") {
        e = attr[K, i, "each"]
        ev = e; sub(/ in .*$/, "", ev); el = e; sub(/^.* in /, "", el)
        n = split(value(el), items, ",")
        m = 0
        for (j = 1; j <= n; j++) { items[j] = trim(items[j]); if (items[j] != "") { m++; items[m] = items[j] } }
        if (!m) { st[i] = "done"; val[i] = "no items"; emit("R\t" nid[K, i] "\tdone\tno items"); return 1 }
    }
    x = splitlist(pins[c], ins)
    for (j = 1; j <= m; j++) {
        id = runfm["run"] "." nid[K, i] (gen[i] > 1 ? ".g" gen[i] : "") (kind(K, i) == "map" ? "-" j : "")
        nk[i]++; kid[i, nk[i]] = id
        emit("C\t" nid[K, i] "\t" id "\t" pid[c] "\t" pver[c])
        for (y = 1; y <= x; y++) {
            v = (ins[y] == ev) ? items[j] : value(ins[y])
            emit("I\t" id "\t" ins[y] "\t" v)
        }
    }
    return 1
}

# kids(i) — "complete" when every child run of i is, "failed:<id>" at the first failed one, else "".
function kids(i,   j, s) {
    for (j = 1; j <= nk[i]; j++) {
        s = (kid[i, j] in kstate) ? kstate[kid[i, j]] : "running"
        if (s == "failed") return "failed:" kid[i, j]
        if (s != "complete") return ""
    }
    return "complete"
}

# settle — the process's own moves, until nothing changes. Every move only goes forward except a reopen, and a
# node reopens at most once per settle, so it always ends, even on a run that contradicts itself.
function settle(   i, changed, s, x, nv, ro) {
    nv = 0
    for (x in vers) if (!(x in lver) || (lver[x] "") != (vers[x] "")) { emit("V\t" x "\t" vers[x]); nv = 1 }
    if (nv) return
    do {
        changed = 0
        for (i = 1; i <= nn[K]; i++) {
            if (nest(i) && !(i in ro) && (st[i] == "done" || st[i] == "failed") && (x = rekid(i)) != "") {
                ro[i] = 1; reopen(i, "child run " x " is " kstate[x] " again"); emit("O\t" nid[K, i] "\t" stale[i]); changed = 1; continue
            }
            if (st[i] != "" || waiting(i) != "") continue
            if (!whenok(i)) { st[i] = "skipped"; emit("S\t" nid[K, i] "\t" attr[K, i, "when"]); changed = 1; continue }
            if (kind(K, i) == "wait" && due(i) != "" && (NOW "") >= due(i)) {
                st[i] = "done"; val[i] = "until " attr[K, i, "until"] " passed"
                emit("R\t" nid[K, i] "\tdone\t" val[i]); changed = 1; continue
            }
            if (!nest(i)) continue
            if (!nk[i]) { if (spawn(i)) changed = 1; continue }
            s = kids(i)
            if (s == "complete") {
                st[i] = "done"; val[i] = nk[i] " child runs complete"
                emit("R\t" nid[K, i] "\tdone\t" val[i]); changed = 1
            } else if (s != "") {
                sub(/^failed:/, "", s)
                failnode(i, s " failed"); emit("R\t" nid[K, i] "\tfail\t" s " failed"); changed = 1
            }
        }
    } while (changed)
}

function runstate(   i, all, esc, rw, x) {
    all = 1; esc = 0; rw = 0
    for (x in pend) rw = 1
    for (i = 1; i <= nn[K]; i++) {
        if (st[i] == "failed") return "failed"
        if (st[i] == "escalated") esc = 1
        if (st[i] == "rework") rw = 1
        if (!isterm(i)) all = 0
    }
    return rw ? "rework" : all ? "complete" : (esc ? "escalated" : "running")
}

function ready(i) { return st[i] == "" && waiting(i) == "" && !nk[i] }

function shown(i) {
    if (st[i] == "answered") return "answer:" val[i]
    if (st[i] == "approved") return "approve:" val[i]
    if (st[i] == "rework") return "rework:" val[i]
    if (st[i] != "") return st[i]
    if (nk[i]) return "running"
    if (ready(i) && kind(K, i) == "wait") return due(i) != "" ? "waiting" : "check"
    return ready(i) ? "ready" : "open"
}

# what(i) — "question L2", "map -> child, per item", "approval L0, by user".
function what(i,   kd, l, s) {
    kd = kind(K, i); l = attr[K, i, "level"]
    if (kd == "approval" && l == "") l = "L0"
    s = kd (l == "" ? "" : " " l)
    if (nest(i)) s = s " -> " attr[K, i, "run"] (kd == "map" ? ", per item" : "")
    if (kd == "approval" && attr[K, i, "by"] != "") s = s ", by " attr[K, i, "by"]
    return s
}

function header(   j, s) {
    print "run: " runfm["run"]
    print "process: " pid[K] " " pver[K] (runfm["parent"] == "" ? "" : "  (child of " runfm["parent"] ")")
    print "state: " runstate()
    s = ""
    for (j = 1; j <= ninput; j++) s = s (j > 1 ? ", " : "") inorder[j] "=" inval[inorder[j]]
    if (s != "") print "inputs: " s
}

# dflt(i) — the default that holds now: the first alternative whose condition is true; "" when none.
function dflt(i,   n, j, DV, DC) {
    n = defaults(attr[K, i, "default"], DV, DC)
    for (j = 1; j <= n; j++) if (condok(DC[j])) return DV[j]
    return ""
}

function detail(i,   key, a, b, j, v) {
    split("options default run done out on-fail from", key, " ")
    for (j = 1; j <= 7; j++) {
        v = (key[j] == "default") ? dflt(i) : attr[K, i, key[j]]
        if (v != "" && !(key[j] == "run" && nest(i))) print "  " key[j] ": " v
    }
    a = 1; b = ntext[K, i]
    while (a <= b && text[K, i, a] ~ /^[ ]*$/) a++
    while (b >= a && text[K, i, b] ~ /^[ ]*$/) b--
    for (j = a; j <= b; j++) print "  > " text[K, i, j]
}

function kidlines(i, ind,   j, id) {
    for (j = 1; j <= nk[i]; j++) {
        id = kid[i, j]
        print ind id " (" ((id in kstate) ? kstate[id] : "running") ")" ((id in kdigest) && kdigest[id] != "" ? ": " kdigest[id] : "")
    }
}

# digest() — what the AI has done in this run so far, in order: "bump answer:major, version done, each running".
function digest(   t, n, i, s) {
    n = order(K); s = ""
    for (t = 1; t <= n; t++) {
        i = ord[K, t]
        if ((ai(K, i) || nest(i)) && shown(i) != "ready" && shown(i) != "open") s = s (s == "" ? "" : ", ") nid[K, i] " " shown(i)
    }
    return s
}

# covers(i) — an approval's digest: the AI nodes it covers here, then each covered child run.
function covers(i,   A, t, n, x, s) {
    ancestors(K, i, A)
    n = order(K); s = ""
    for (t = 1; t <= n; t++) {
        x = ord[K, t]
        if ((x in A) && ai(K, x)) s = s (s == "" ? "" : ", ") nid[K, x] " " shown(x)
    }
    if (s != "") print "  covers: " s
    for (t = 1; t <= n; t++) {
        x = ord[K, t]
        if ((x in A) && nk[x]) kidlines(x, "  child ")
    }
}

function shownext(   i, t, n, any, w, x) {
    header()
    if (runstate() == "failed") {
        for (i = 1; i <= nn[K]; i++) if (st[i] == "failed")
            print "failed: " nid[K, i] (whyf[i] == "" ? "" : " — " whyf[i]) " (on-fail: " onfail(i) ")"
        return
    }
    if (runstate() == "complete") { print "complete: nothing left to do"; return }
    n = order(K); any = 0
    for (t = 1; t <= ninput; t++) if ((x = inorder[t]) in pend) {
        any = 1; print "rework " x " changed (" pend[x] ") — choose where rework starts: redo " runfm["run"] " <step>, here or in a child run; or reviewed " runfm["run"] " " x " when it needs none"
    }
    for (t = 1; t <= n; t++) {
        i = ord[K, t]
        if (st[i] == "rework") {
            any = 1; print "rework " nid[K, i] " (" what(i) ") = " val[i] " — choose where rework starts: redo " runfm["run"] " <step> (the earliest step the change affects); or record another outcome"
            covers(i)
        }
        if (st[i] == "escalated") { any = 1; print "escalated " nid[K, i] " (" what(i) ") — failed: " whyf[i] "; a human decides: record done or fail"; detail(i) }
        else if (st[i] == "" && nk[i]) { any = 1; print "running " nid[K, i] " (" what(i) ") — drive each child run with next <child id>"; kidlines(i, "  ") }
        else if (ready(i) && kind(K, i) == "wait" && due(i) != "") { any = 1; print "waiting " nid[K, i] " (wait until " attr[K, i, "until"] " UTC)" }
        else if (ready(i) && kind(K, i) == "wait") { any = 1; print "check " nid[K, i] " (wait) — run " attr[K, i, "check"] "; record done when it passes"; detail(i) }
        else if (ready(i)) {
            w = who(i)
            any = 1; print "ready " nid[K, i] " (" what(i) ")" (w != "" && w != "user" ? " — waits for " w : "") (stale[i] != "" ? " — stale: " stale[i] : ""); detail(i)
            if (kind(K, i) == "approval") covers(i)
            if (i in prev) print "  previous answer: " prev[i] " — the same again: keep " runfm["run"] " " nid[K, i]
        }
    }
    if (!any) print "waiting: nothing is ready"
}

function showstatus(   t, n, i) {
    header()
    n = order(K)
    for (t = 1; t <= n; t++) {
        i = ord[K, t]
        print row("", onum[K, t], K, i, shown(i) (stale[i] != "" && st[i] == "" ? ", stale" : ""))
        if (nk[i]) kidlines(i, "           child ")
    }
}

function refuse(msg) { print msg; exit 1 }

# request() — the text to send to whoever a ready question or approval waits for: self-contained, fit
# to paste into any channel (mail, chat, a file in the exchange folder).
function request(   i, kd, j, s, a, b, w) {
    if (!((K SUBSEP NODE) in ni)) refuse("no node " NODE " in " pid[K])
    i = ni[K, NODE]; kd = kind(K, i)
    if (isterm(i)) refuse(NODE " is already " st[i])
    if ((s = waiting(i)) != "") refuse(NODE " is not ready: it needs " s)
    if (kd != "question" && kd != "approval") refuse(NODE " is a" (kd == "action" ? "n " : " ") kd ": only a question or an approval is asked of someone")
    w = who(i)
    print "Request: " NODE " (" kd ") in " pid[K] " " pver[K] ", run " runfm["run"]
    if (w != "") print "For: " w
    if (attr[K, i, "ask"] != "") { print ""; print attr[K, i, "ask"]; print ""; answerhow(i, kd); return }
    s = ""
    for (j = 1; j <= ninput; j++) s = s (j > 1 ? ", " : "") inorder[j] "=" inval[inorder[j]]
    if (s != "") print "Context: " s
    a = 1; b = ntext[K, i]
    while (a <= b && text[K, i, a] ~ /^[ ]*$/) a++
    while (b >= a && text[K, i, b] ~ /^[ ]*$/) b--
    if (a <= b) print ""
    for (j = a; j <= b; j++) { s = text[K, i, j]; sub(/^>[ ]?/, "", s); print s }
    if (a <= b) print ""
    if (kd == "approval") covers(i)
    answerhow(i, kd)
}

# answerhow(i, kd) — the end of a request: the options, the default and how to answer.
function answerhow(i, kd,   s) {
    if (attr[K, i, "options"] != "") print "Options: " attr[K, i, "options"]
    if ((s = dflt(i)) != "") print "Default: " s
    if (attr[K, i, "options"] != "") print "Answer with one of: " attr[K, i, "options"]
    else if (kd == "approval") print "Answer: accepted, or what has to change"
    else print "Answer with your value."
}

function check(   i, kd, s, m, opts, x, found, v, j) {
    s = runstate()
    if (s == "failed" || s == "complete") refuse("the run is " s)
    if (!((K SUBSEP NODE) in ni)) refuse("no node " NODE " in " pid[K])
    i = ni[K, NODE]; kd = kind(K, i); v = VALUE
    if (isterm(i)) refuse(NODE " is already " st[i])
    if (st[i] == "escalated" && EVENT != "done" && EVENT != "fail") refuse(NODE " is escalated: record done or fail")
    if ((s = waiting(i)) != "") refuse(NODE " is not ready: it needs " s)
    if (nest(i) && st[i] != "escalated") {
        s = ""; for (j = 1; j <= nk[i]; j++) s = s (j > 1 ? ", " : "") kid[i, j]
        refuse(NODE " runs as child runs (" s "): record into them")
    }
    if (kd == "question" && EVENT != "answer") refuse(NODE " is a question: record answer <value>")
    if (kd == "approval" && EVENT != "approve") refuse(NODE " is an approval: record approve <outcome>")
    if (kd != "question" && kd != "approval" && EVENT != "done" && EVENT != "fail") refuse(NODE " is a" (kd == "action" ? "n " : " ") kd ": record done or fail")
    if (kd == "question" || kd == "approval") {
        m = splitopts(attr[K, i, "options"], opts)
        if (kd == "approval" && !m && v == "") v = "accepted"
        if (v == "") refuse(NODE " needs a value" (m ? ": one of " attr[K, i, "options"] : ""))
        if (m) {
            found = 0
            for (x = 1; x <= m; x++) if ((opts[x] "") == (v "")) found = 1
            if (!found) refuse(v " is not one of " attr[K, i, "options"])
        }
    }
    print v
}

# epoch(t) — seconds since 1970 of "YYYY-MM-DDTHH:MM:SSZ" (UTC; no mktime in BSD awk); 0 when malformed.
function epoch(t,   y, m, d, a, era, yoe, doy, doe) {
    if (t !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/) return 0
    y = substr(t, 1, 4) + 0; m = substr(t, 6, 2) + 0; d = substr(t, 9, 2) + 0
    if (m <= 2) y--
    era = int(y / 400); yoe = y - era * 400
    doy = int((153 * (m + (m > 2 ? -3 : 9)) + 2) / 5) + d - 1
    doe = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
    a = era * 146097 + doe - 719468
    return a * 86400 + substr(t, 12, 2) * 3600 + substr(t, 15, 2) * 60 + substr(t, 18, 2)
}

# accepts(j) — 1 when approval j's outcome accepts: `accepted`, or the first of its options.
function accepts(j,   O) {
    if ((val[j] "") == "accepted") return 1
    return splitopts(attr[K, j, "options"], O) && (O[1] "") == (val[j] "")
}

# telemetry() — see MODE=telemetry above.
function telemetry(   i, j, A, out, from, d, x) {
    for (i = 1; i <= nn[K]; i++) {
        if (kind(K, i) != "question" && kind(K, i) != "action") continue
        if (st[i] != "done" && st[i] != "answered") continue
        out = (tfail[i] || nreset[i]) ? "rework" : "clean"
        for (j = 1; j <= nn[K] && out == "clean"; j++) {
            if (kind(K, j) != "approval" || (st[j] != "approved" && st[j] != "rework")) continue
            ancestors(K, j, A)
            if ((i in A) && !accepts(j)) out = "rework"
        }
        from = epoch(runfm["started"])
        for (j = 1; j <= nd[K, i]; j++) if ((d = dep[K, i, j]) && epoch(rtime[d]) > from) from = epoch(rtime[d])
        x = epoch(rtime[i]); x = (x && from && x >= from) ? int((x - from) / 60 + 0.5) : ""
        print runfm["run"] "\t" runfm["started"] "\t" pid[K] "\t" nid[K, i] "\t" attr[K, i, "level"] "\t" kind(K, i) "\t" out "\t" x "\t" val[i]
    }
}

# reach(k) — print the file of k and of every process its call/map nodes run, each once.
function reach(k,   i, c) {
    if (k in reached) return
    reached[k] = 1
    print "F\t" pfile[k] "\t" pbare[k] "\t" plib[k]
    for (i = 1; i <= nn[k]; i++) if ((c = runs(k, i))) reach(c)
}

END {
    build()
    if (MODE == "start") {
        if (!((ROOT "") in pk)) {
            h = (index(ROOT, "/") ? "" : elsewhere(ROOT))
            print "no process " ROOT " in the definitions" (h == "" ? "" : "; a bare id is the project's own: did you mean " h "?"); exit 1
        }
        reach(pk[ROOT ""])
        print "V\t" pid[pk[ROOT ""]] "\t" pver[pk[ROOT ""]]
        n = splitlist(pins[pk[ROOT ""]], tmp)
        for (j = 1; j <= n; j++) print "I\t" tmp[j]
        exit 0
    }
    if (!((runfm["process"] "") in pk)) { print "the run's snapshot has no process " runfm["process"]; exit 1 }
    K = pk[runfm["process"] ""]
    apply(); settle()
    if (MODE == "settle") { for (j = 1; j <= nout; j++) print outl[j]; exit 0 }
    if (MODE == "state") { print runstate(); exit 0 }
    if (MODE == "summary") { print runstate() "\t" digest(); exit 0 }
    if (MODE == "next") { shownext(); exit 0 }
    if (MODE == "waits") {
        if (runstate() == "failed" || runstate() == "complete") exit 0
        for (t = 1; t <= ninput; t++) if ((x = inorder[t]) in pend) print "user\t" x "\tinput changed: choose where rework starts"
        n = order(K)
        for (t = 1; t <= n; t++) {
            i = ord[K, t]
            if (st[i] == "rework") print "user\t" nid[K, i] "\t" what(i) " = " val[i] ": choose where rework starts"
            else if (ready(i) && who(i) != "") print who(i) "\t" nid[K, i] "\t" what(i)
        }
        exit 0
    }
    if (MODE == "status") { showstatus(); exit 0 }
    if (MODE == "check") { check(); exit 0 }
    if (MODE == "request") { request(); exit 0 }
    if (MODE == "kindof") { if (!((K SUBSEP NODE) in ni)) refuse("no node " NODE " in " pid[K]); print kind(K, ni[K, NODE]); exit 0 }
    if (MODE == "telemetry") { telemetry(); exit 0 }
    if (MODE == "keep") {
        if (!((K SUBSEP NODE) in ni)) refuse("no node " NODE " in " pid[K])
        i = ni[K, NODE]; s = kind(K, i)
        if (s != "question") refuse(NODE " is a" (s == "action" || s == "approval" ? "n " : " ") s ": only a question's answer is kept")
        if (isterm(i)) refuse(NODE " is already " st[i])
        if (!(i in prev)) refuse(NODE " has no previous answer to keep")
        print prev[i]; exit 0
    }
    if (MODE == "redo") {
        if (!((K SUBSEP NODE) in ni)) refuse("no node " NODE " in " pid[K])
        i = ni[K, NODE]
        if (st[i] == "" && !nk[i]) refuse(NODE " has nothing to redo: it has no result yet")
        exit 0
    }
    if (MODE == "pending") { for (t = 1; t <= ninput; t++) if ((inorder[t] "") in pend) print inorder[t]; exit 0 }
    if (MODE == "reviewcheck") { if (!((NAME "") in pend)) refuse("no change of " NAME " waits for review"); exit 0 }
    if (MODE == "setcheck") {
        n = splitlist(pins[K], tmp); x = 0
        for (j = 1; j <= n; j++) if ((tmp[j] "") == NAME) x = 1
        if (!x) refuse(NAME " is not an input of " pid[K])
        print ((NAME in inval) && (inval[NAME] "") == (VALUE "")) ? "same" : "new"; exit 0
    }
    print "run.awk: unknown mode " MODE; exit 2
}
