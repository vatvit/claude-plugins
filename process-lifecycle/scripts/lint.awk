# lint.awk — the rules of references/format.md "What lint checks". Prints one finding per line:
#   file <TAB> line <TAB> LEVEL code id: message
# process.sh sorts them and prints the summary. Needs graph.awk loaded first.

function find(file, line, level, code, id, msg) {
    print file "\t" line "\t" level " " code " " id ": " msg
}

function err(k, i, key, code, msg,   l) {
    l = (key != "" && ((k SUBSEP i SUBSEP key) in aline)) ? aline[k, i, key] : nline[k, i]
    find(pfile[k], l, "ERROR", code, nid[k, i], msg)
}

function warn(k, i, key, code, msg,   l) {
    l = (key != "" && ((k SUBSEP i SUBSEP key) in aline)) ? aline[k, i, key] : nline[k, i]
    find(pfile[k], l, "WARN", code, nid[k, i], msg)
}

# childload(k) — AI nodes of k not covered inside k, counting its uncovered call/map children too.
function childload(k,   i, c, n) {
    if (k in loadm) return loadm[k]
    if (k in loadv) return 0
    loadv[k] = 1; n = 0
    for (i = 1; i <= nn[k]; i++) {
        if (covered[k, i]) continue
        if (ai(k, i)) n++
        else if ((c = runs(k, i))) n += childload(c)
    }
    delete loadv[k]
    loadm[k] = n
    return n
}

# depth(k) — how many processes deep k's call/map chain goes; a loop is reported once per closing node.
function depth(k,   i, c, m, d) {
    if (k in depm) return depm[k]
    if (k in depv) return 0
    depv[k] = 1; m = 0
    for (i = 1; i <= nn[k]; i++) {
        if (!(c = runs(k, i))) continue
        if (c in depv) {
            if (!((k SUBSEP i) in looped)) {
                looped[k, i] = 1
                warn(k, i, "run", "recursion", "runs " pid[c] ", which is already running above it")
            }
            continue
        }
        d = depth(c)
        if (d > m) m = d
    }
    delete depv[k]
    depm[k] = m + 1
    return depm[k]
}

# checkcond(k, i, key, s, where) — a condition (of `when`, or of an alternative in `default`) must be
# `<ref> = <value>` terms joined by and/or, each ref an answer (question/approval) this node needs, or an
# input. `where` is appended to each message (" in default").
function checkcond(k, i, key, s, where,   n, t, ref, val, r, A, R, O, V, C, opts, m, x, found) {
    n = whenterms(s, R, O, V, C)
    if (!n) { err(k, i, key, "when", "\"" s "\"" where " is not a condition over answers — a judgement is a question node"); return }
    ancestors(k, i, A)
    for (t = 1; t <= n; t++) {
        ref = R[t]; val = V[t]
        if ((k SUBSEP ref) in ni) {
            r = ni[k, ref]
            if (kind(k, r) != "question" && kind(k, r) != "approval") {
                err(k, i, key, "when-ref", ref where " is a" (kind(k, r) == "action" ? "n " : " ") kind(k, r) ", not an answer"); continue
            }
            m = splitopts(attr[k, r, "options"], opts)
            if (m) {
                found = 0
                for (x = 1; x <= m; x++) if ((opts[x] "") == (val "")) found = 1
                if (!found) err(k, i, key, "when-value", val where " is not one of " ref "'s options (" attr[k, r, "options"] ")")
            }
            if (!(r in A)) err(k, i, key, "when-order", "reads " ref where " but does not need it, so it may run first")
        } else if (!((k SUBSEP ref) in pinput)) {
            err(k, i, key, "when-ref", ref where " is neither a node nor an input of " pid[k])
        }
    }
}

# checkchild(k, i) — what a call/map gives its child run. A map's `each: <input> in <list>` names the
# child input that receives each item and the needed node (or input) holding the list; every other child
# input is filled by name, from an input of this process or a node this one needs.
function checkchild(k, i,   c, e, ev, el, j, found, A, n, ins, x) {
    c = runs(k, i); ev = ""
    if (kind(k, i) == "map") {
        e = attr[k, i, "each"]
        if (e !~ /^[a-z0-9][a-z0-9-]* in [a-z0-9][a-z0-9-]*$/) {
            err(k, i, "each", "each", "a map needs each: <child input> in <the node or input holding the list>")
        } else {
            ev = e; sub(/ in .*$/, "", ev); el = e; sub(/^.* in /, "", el)
            found = 0
            for (j = 1; j <= nd[k, i]; j++) if ((depname[k, i, j] "") == el) found = 1
            if (!found) err(k, i, "each", "each", el " is not in needs, so the list may not exist yet")
            if (c && !((c SUBSEP ev) in pinput)) err(k, i, "each", "each", ev " is not an input of " pid[c])
        }
    }
    if (!c) return
    ancestors(k, i, A)
    n = splitlist(pins[c], ins)
    for (x = 1; x <= n; x++) {
        if ((ins[x] "") == ev || ((k SUBSEP ins[x]) in pinput)) continue
        if (((k SUBSEP ins[x]) in ni) && (ni[k, ins[x]] in A)) continue
        err(k, i, "run", "child-input", pid[c] " needs input " ins[x] ": neither an input of " pid[k] " nor a node " nid[k, i] " needs")
    }
}

# checkwait(k, i) — a wait has exactly one of until (a UTC date, optionally with a time) and check (a
# script with plain arguments: Claude runs it, so nothing in it may be read by a shell as more).
function checkwait(k, i,   u, c) {
    u = attr[k, i, "until"]; c = attr[k, i, "check"]
    if ((u == "") == (c == "")) { err(k, i, "", "wait", "a wait has exactly one of until: <date> and check: <script>"); return }
    if (u != "" && u !~ /^[0-9][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]( [0-2][0-9]:[0-5][0-9])?$/)
        err(k, i, "until", "until", "\"" u "\" is not YYYY-MM-DD or YYYY-MM-DD HH:MM (UTC)")
    if (c != "" && c ~ /[;&$`<>|]/)
        err(k, i, "check", "check", "a check is a script with plain arguments: no ; & $ ` < > |")
}

# checkrework(k, i) — rework: names outcomes of an approval that mean another round; each is one of its options.
function checkrework(k, i,   R, n, opts, m, x, y, found) {
    if (kind(k, i) != "approval") { err(k, i, "rework", "rework", "rework: names outcomes of an approval"); return }
    m = splitopts(attr[k, i, "options"], opts)
    if (!m) { err(k, i, "rework", "rework", "rework: needs options: to name outcomes from"); return }
    n = splitopts(attr[k, i, "rework"], R)
    for (y = 1; y <= n; y++) {
        found = 0
        for (x = 1; x <= m; x++) if ((opts[x] "") == (R[y] "")) found = 1
        if (!found) err(k, i, "rework", "rework", R[y] " is not one of the options (" attr[k, i, "options"] ")")
    }
}

function checknode(k, i,   kd, l, j, nm, key, opts, m, x, found, f, A, cnt, c, DV, DC, nd2, y, h) {
    if (!isid(nid[k, i])) err(k, i, "", "bad-id", "a node id is lowercase letters, digits and -")
    if (ni[k, nid[k, i]] != i) err(k, i, "", "dup-node", "a second node with this id (first on line " nline[k, ni[k, nid[k, i]]] ")")

    for (j = 1; j <= nkeys[k, i]; j++) {
        key = kname[k, i, j]
        if (index(KNOWNKEYS, " " key " ") == 0) warn(k, i, key, "key", "unknown key \"" key "\"")
    }

    kd = kind(k, i); l = attr[k, i, "level"]
    if (kd == "") err(k, i, "", "kind", "kind is missing")
    else if (kd !~ /^(question|action|approval|call|map|wait)$/) err(k, i, "kind", "kind", "unknown kind \"" kd "\"")

    if (l != "" && l !~ /^L[0-4]$/) err(k, i, "level", "level", "unknown level \"" l "\" (L0–L4)")
    else if (l == "" && (kd == "question" || kd == "action")) err(k, i, "", "level", "a " kd " needs a level")
    else if (kd == "approval" && l != "" && l != "L0") err(k, i, "level", "level", "an approval is always L0")

    for (j = 1; j <= nd[k, i]; j++) {
        nm = depname[k, i, j]
        if (!dep[k, i, j] && !((k SUBSEP nm) in pinput))
            err(k, i, "needs", "needs", nm " is neither a node nor an input of " pid[k])
    }

    if (attr[k, i, "when"] != "") checkcond(k, i, "when", attr[k, i, "when"], "")

    if (kd == "call" || kd == "map") {
        if (attr[k, i, "run"] == "") err(k, i, "", "run", "a " kd " needs run: <process>")
        else if (!runs(k, i)) {
            h = (index(attr[k, i, "run"], "/") ? "" : elsewhere(attr[k, i, "run"]))
            err(k, i, "run", "run", "no process " attr[k, i, "run"] (plib[k] == "" ? "" : " in library " plib[k]) " among the given files" (h == "" ? "" : "; a bare id is looked up in its own library only: did you mean " h "?"))
        }
        checkchild(k, i)
    } else if (l == "L4" && attr[k, i, "run"] == "") {
        err(k, i, "", "run", "an L4 node is a script: run: <script>")
    }

    if (kd == "approval" && attr[k, i, "by"] == "") err(k, i, "", "by", "an approval needs by: <who>")
    if (attr[k, i, "from"] != "" && kd != "question") err(k, i, "from", "from", "from: names who answers a question; an approval says by:")
    if (kd == "wait") checkwait(k, i)
    if (attr[k, i, "rework"] != "") checkrework(k, i)
    if (attr[k, i, "ask"] != "" && kd != "question" && kd != "approval")
        err(k, i, "ask", "ask", "ask: is what a question or an approval asks of someone")

    if (kd == "question" && attr[k, i, "default"] != "") {
        m = splitopts(attr[k, i, "options"], opts)
        nd2 = defaults(attr[k, i, "default"], DV, DC)
        for (y = 1; y <= nd2; y++) {
            if (m) {
                found = 0
                for (x = 1; x <= m; x++) if ((opts[x] "") == (DV[y] "")) found = 1
                if (!found) err(k, i, "default", "default", DV[y] " is not one of the options (" attr[k, i, "options"] ")")
            }
            if (DC[y] != "") checkcond(k, i, "default", DC[y], " in default")
        }
    }

    f = attr[k, i, "on-fail"]
    if (f != "" && f != "fail" && f != "escalate" && f !~ /^retry [1-9][0-9]*$/)
        err(k, i, "on-fail", "on-fail", "\"" f "\" is not fail, retry N or escalate")
    else if ((kd == "call" || kd == "map") && f ~ /^retry/)
        err(k, i, "on-fail", "on-fail", "a " kd " cannot retry its child runs: fail or escalate")

    if (ai(k, i) && !covered[k, i] && !outside(k))
        err(k, i, "", "uncovered", "an " l " node with no approval after it, here or after the call/map that runs " pid[k])

    if (kd == "approval") {
        ancestors(k, i, A); cnt = 0
        for (x in A) {
            if (ai(k, x)) cnt++
            else if ((c = runs(k, x))) cnt += childload(c)
        }
        if (cnt > MAXAPPROVAL)
            warn(k, i, "", "approval-size", "covers " cnt " AI nodes (a map child counted once) — more than " MAXAPPROVAL " risks a rubber stamp")
    }
}

END {
    build()
    for (x = 1; x <= nf; x++) find(ffile[x], 1, "ERROR", "not-a-definition", ffile[x], "no process: in the frontmatter")
    for (k = 1; k <= np; k++) {
        if (pid[k] == "" || pver[k] == "") find(pfile[k], pline[k], "ERROR", "frontmatter", pid[k], "process and version are required")
        if (!isid(pbare[k])) find(pfile[k], pline[k], "ERROR", "bad-id", pid[k], "a process id is lowercase letters, digits and -")
        n = splitlist(prev[k], tmp)
        for (j = 1; j <= n; j++) if (!((k SUBSEP tmp[j]) in pinput))
            find(pfile[k], pline[k], "ERROR", "review", pid[k], tmp[j] " is not an input of " pid[k] ": review: names inputs")
        if (pk[pid[k]] != k) find(pfile[k], pline[k], "ERROR", "dup-process", pid[k], "also defined in " pfile[pk[pid[k]]])

        cyc = ""; first = 0
        for (i = 1; i <= nn[k]; i++) {
            checknode(k, i)
            if (!lay[k, i]) { cyc = cyc (cyc == "" ? "" : " ") nid[k, i]; if (!first) first = i }
        }
        if (first) err(k, first, "needs", "cycle", cyc " need each other in a loop")
    }
    for (k = 1; k <= np; k++) {
        d = depth(k)
        caller = 0
        for (q = 1; q <= np; q++) for (i = 1; i <= nn[q]; i++)
            if (runs(q, i) == k) caller = 1
        if (!caller && d > MAXDEPTH)
            find(pfile[k], pline[k], "WARN", "depth", pid[k], "call/map nest " d " processes deep — more than " MAXDEPTH)
    }
}
