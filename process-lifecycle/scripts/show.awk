# show.awk — print process ROOT in its derived order: one numbered line per layer of `needs`, nodes of
# one layer under one number, children of call/map expanded below their node. Nodes in a cycle come
# last, numbered "?". Needs graph.awk loaded first. Output is ASCII so columns line up on every awk.

function child(ind, k, i,   c, r) {
    if (kind(k, i) != "call" && kind(k, i) != "map") return
    r = attr[k, i, "run"]
    if (r == "") return
    c = runs(k, i)
    if (!c) print ind "      " r " (not given)"
    else if (c in onstack) print ind "      " r " (recursive)"
    else proc(ind "      ", c)
}

function proc(ind, k,   t, n) {
    onstack[k] = 1
    print ind pid[k] " " pver[k]
    n = order(k)
    for (t = 1; t <= n; t++) {
        print row(ind, onum[k, t], k, ord[k, t], "")
        child(ind, k, ord[k, t])
    }
    delete onstack[k]
}

END {
    build()
    if (!((ROOT "") in pk)) {
        h = (index(ROOT, "/") ? "" : elsewhere(ROOT))
        print "process-lifecycle: no process " ROOT " in the given files" (h == "" ? "" : "; a bare id is the project's own: did you mean " h "?") > "/dev/stderr"; exit 1
    }
    proc("", pk[ROOT ""])
}
