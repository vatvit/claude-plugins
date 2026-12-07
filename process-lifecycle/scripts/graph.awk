# graph.awk — loads parse.awk's records into arrays and holds the graph functions lint.awk and
# show.awk share. Run as `awk -f graph.awk -f <consumer>.awk records`; the consumer's END calls
# build() first.
#
# Processes are numbered k = 1..np in load order; pk[id] is the first k with that full id (a duplicate
# is reported by lint and otherwise ignored). A process's full id is <library>/<id>, or the bare id in a
# library with no name (the project's own). prev[k] lists the inputs it reviews rather than reads
# (previewed[k, name]). LIBS, when given, is a file of file<TAB>library. Nodes of k are i = 1..nn[k] in file order; ni[k, id] is the
# first i with that id. attr[k, i, key] / aline[k, i, key] hold each key line's value and line.
#
# Every id, name and value is compared as a string (`(x "") == y`): an id may look like a number, and
# awk compares two number-looking strings numerically (root CLAUDE.md, awk portability traps).

BEGIN {
    FS = "\t"
    MAXAPPROVAL = 20   # AI nodes one approval may cover before lint warns
    MAXDEPTH = 3       # call/map nesting levels before lint warns
    KNOWNKEYS = " kind level needs when run each options default by from until check done out on-fail rework ask "
    while (LIBS != "" && (getline line < LIBS) > 0) { split(line, c, "\t"); libof[c[1]] = c[2] }
    if (LIBS != "") close(LIBS)
}

$1 == "F" { nf++; ffile[nf] = $2; next }

$1 == "P" {
    np++; k = np
    plib[k] = (($2 "") in libof) ? libof[$2 ""] : ""
    pbare[k] = $4; pid[k] = (plib[k] == "" ? "" : plib[k] "/") $4
    pfile[k] = $2; pline[k] = $3; pver[k] = $5; pins[k] = $6; prev[k] = $8
    if (!((pid[k] "") in pk)) pk[pid[k] ""] = k
    curk[$2] = k
    n = splitlist($6, tmp); for (j = 1; j <= n; j++) pinput[k, tmp[j]] = 1
    n = splitlist($8, tmp); for (j = 1; j <= n; j++) previewed[k, tmp[j]] = 1
    next
}

$1 == "N" {
    if (!(($2 "") in curk)) next
    k = curk[$2]; nn[k]++; i = nn[k]
    nid[k, i] = $5; nline[k, i] = $3
    if (!((k SUBSEP $5) in ni)) ni[k, $5] = i
    next
}

$1 == "A" {
    if (!(($2 "") in curk)) next
    k = curk[$2]; i = nn[k]
    nkeys[k, i]++; kname[k, i, nkeys[k, i]] = $6
    attr[k, i, $6] = $7; aline[k, i, $6] = $3
    next
}

$1 == "T" {
    if (!(($2 "") in curk)) next
    k = curk[$2]; i = nn[k]
    ntext[k, i]++; text[k, i, ntext[k, i]] = $6
    next
}

# splitlist(s, out) — "[a, b]" or "a, b" → out[1..n]; returns n.
function splitlist(s, out,   n, j, m, t) {
    split("", out)
    gsub(/^[ ]*\[|\][ ]*$/, "", s)
    if (s ~ /^[ ]*$/) return 0
    m = split(s, t, ",")
    n = 0
    for (j = 1; j <= m; j++) {
        gsub(/^[ ]+|[ ]+$/, "", t[j])
        if (t[j] != "") { n++; out[n] = t[j] }
    }
    return n
}

# splitopts(s, out) — "a | b | c" → out[1..n]; returns n.
function splitopts(s, out,   n, j, m, t) {
    split("", out)
    if (s ~ /^[ ]*$/) return 0
    m = split(s, t, "|")
    n = 0
    for (j = 1; j <= m; j++) {
        gsub(/^[ ]+|[ ]+$/, "", t[j])
        if (t[j] != "") { n++; out[n] = t[j] }
    }
    return n
}

function isid(s) { return s ~ /^[a-z0-9][a-z0-9-]*$/ }

function kind(k, i) { return attr[k, i, "kind"] }

# ai(k, i) — 1 when the node is done by AI with a human approving somewhere (L1–L3).
function ai(k, i,   l, kd) {
    kd = kind(k, i); l = attr[k, i, "level"]
    return (kd == "question" || kd == "action") && (l == "L1" || l == "L2" || l == "L3")
}

# runs(k, i) — the child process index a call/map node runs, 0 when none or not loaded.
function runs(k, i,   r) {
    if (kind(k, i) != "call" && kind(k, i) != "map") return 0
    return resolve(k, attr[k, i, "run"])
}

# resolve(k, r) — the process a name means inside process k's library: a bare id is in k's own library,
# a name with / is a full id. 0 when there is none.
function resolve(k, r) {
    r = r ""
    if (index(r, "/") == 0 && plib[k] != "") r = plib[k] "/" r
    return (r in pk) ? pk[r] : 0
}

# elsewhere(r) — the full ids of every process whose bare id is r, comma-separated: a hint for a bare
# name that is not in the library it was looked up in.
function elsewhere(r,   k, s) {
    s = ""
    for (k = 1; k <= np; k++) if ((pbare[k] "") == (r "") && pk[pid[k] ""] == k) s = s (s == "" ? "" : ", ") pid[k]
    return s
}

# build() — resolve every node's `needs` (dep[k, i, j] = node index, 0 for an input or unknown name),
# then layers and approval coverage.
function build(   k, i, j, n, tmp, a, A) {
    for (k = 1; k <= np; k++) {
        for (i = 1; i <= nn[k]; i++) {
            n = splitlist(attr[k, i, "needs"], tmp)
            nd[k, i] = n
            for (j = 1; j <= n; j++) {
                depname[k, i, j] = tmp[j]
                dep[k, i, j] = ((k SUBSEP tmp[j]) in ni) ? ni[k, tmp[j]] : 0
            }
        }
        layers(k)
        for (a = 1; a <= nn[k]; a++) {
            if (kind(k, a) != "approval") continue
            ancestors(k, a, A)
            for (i in A) covered[k, i] = 1
        }
    }
}

# layers(k) — lay[k, i] = 1 + the deepest node it needs; 0 for a node in (or after) a cycle.
# laymax[k] is the deepest layer.
function layers(k,   i, j, d, m, ok, changed, it) {
    for (i = 1; i <= nn[k]; i++) lay[k, i] = 0
    laymax[k] = 0
    for (it = 0; it <= nn[k]; it++) {
        changed = 0
        for (i = 1; i <= nn[k]; i++) {
            if (lay[k, i]) continue
            ok = 1; m = 0
            for (j = 1; j <= nd[k, i]; j++) {
                d = dep[k, i, j]
                if (!d) continue
                if (!lay[k, d]) { ok = 0; break }
                if (lay[k, d] > m) m = lay[k, d]
            }
            if (ok) { lay[k, i] = m + 1; changed = 1; if (m + 1 > laymax[k]) laymax[k] = m + 1 }
        }
        if (!changed) break
    }
}

# ancestors(k, i, out) — out[d] = 1 for every node i needs, directly or through others.
function ancestors(k, i, out,   st, sp, c, j, d) {
    split("", out); sp = 1; st[1] = i
    while (sp > 0) {
        c = st[sp]; sp--
        for (j = 1; j <= nd[k, c]; j++) {
            d = dep[k, c, j]
            if (d && !(d in out)) { out[d] = 1; sp++; st[sp] = d }
        }
    }
}

# outside(k) — 1 when process k is covered from outside: it has callers, and every call/map node that
# runs it is covered in its own process or that process is covered from outside in turn.
function outside(k,   q, i, any, ok) {
    if (k in outm) return outm[k]
    if (k in outv) return 0
    outv[k] = 1; any = 0; ok = 1
    for (q = 1; q <= np; q++)
        for (i = 1; i <= nn[q]; i++)
            if (runs(q, i) == k) {
                any = 1
                if (!covered[q, i] && !outside(q)) ok = 0
            }
    delete outv[k]
    outm[k] = any && ok
    return outm[k]
}

# whenterms(s, R, O, V, C) — a condition split into terms: R[t] ref, O[t] "=" or "!=", V[t] value, C[t]
# the connector before term t ("and" / "or", "" for the first). Returns the number of terms, 0 when it
# does not parse. The one parser of `when`: lint validates with it, run evaluates with it.
function whenterms(s, R, O, V, C,   t, n, j, m) {
    split("", R); split("", O); split("", V); split("", C)
    n = split(s, t, " ")
    if (n % 4 != 3) return 0
    m = 0
    for (j = 1; j <= n; j += 4) {
        if ((t[j + 1] != "=" && t[j + 1] != "!=") || !isid(t[j])) return 0
        m++; R[m] = t[j]; O[m] = t[j + 1]; V[m] = t[j + 2]
        C[m] = (j == 1) ? "" : tolower(t[j - 1])
        if (j > 1 && C[m] != "and" && C[m] != "or") return 0
    }
    return m
}

# defaults(s, DV, DC) — "major if breaking = yes; minor" → DV[n] value, DC[n] its condition ("" for none);
# returns n. The first alternative whose condition holds is the default.
function defaults(s, DV, DC,   t, m, j, n, p) {
    split("", DV); split("", DC)
    m = split(s, t, ";"); n = 0
    for (j = 1; j <= m; j++) {
        gsub(/^[ ]+|[ ]+$/, "", t[j])
        if (t[j] == "") continue
        n++
        if ((p = index(t[j], " if "))) { DV[n] = substr(t[j], 1, p - 1); DC[n] = substr(t[j], p + 4); gsub(/^[ ]+|[ ]+$/, "", DC[n]) }
        else { DV[n] = t[j]; DC[n] = "" }
        gsub(/[ ]+$/, "", DV[n])
    }
    return n
}

# order(k) — the nodes of k in derived order: ord[k, t] = node index, onum[k, t] = its number column
# (" 1. " on a layer's first node, blank after, " ?. " for nodes in a cycle); returns the count.
function order(k,   L, i, t, num) {
    t = 0
    for (L = 1; L <= laymax[k]; L++) {
        num = sprintf("%2d. ", L)
        for (i = 1; i <= nn[k]; i++) {
            if (lay[k, i] != L) continue
            t++; ord[k, t] = i; onum[k, t] = num; num = "    "
        }
    }
    num = " ?. "
    for (i = 1; i <= nn[k]; i++) {
        if (lay[k, i]) continue
        t++; ord[k, t] = i; onum[k, t] = num; num = "    "
    }
    return t
}

# Letters, not bytes: awk runs under LC_ALL=C (process.sh), where a UTF-8 letter is a lead byte and its
# continuation bytes (\200-\277); a letter is counted once, and a cut never lands inside one.
function cont(c) { return c >= "\200" && c < "\300" }
function width(s,   i, w) { w = 0; for (i = 1; i <= length(s); i++) if (!cont(substr(s, i, 1))) w++; return w }

# fit(s, n) — s padded to n letters, or cut to n with "..." when longer.
function fit(s, n,   i, w, e) {
    if ((w = width(s)) > n) {
        w = 0; e = 0
        for (i = 1; i <= length(s); i++) {
            if (!cont(substr(s, i, 1)) && ++w > n - 3) break
            e = i
        }
        s = substr(s, 1, e) "..."; w = n
    }
    while (w < n) { s = s " "; w++ }
    return s
}

# row(ind, num, k, i, state) — one node as show and status print it; state is a column of its own when
# given. ASCII only, so the columns line up on every awk.
function row(ind, num, k, i, state,   kd, l, line, st) {
    kd = kind(k, i); l = attr[k, i, "level"]
    if (kd == "approval" && l == "") l = "L0"
    st = (state == "") ? "" : fit(state, 16) " "
    line = sprintf("%s  %s%s%-16s %-8s %-2s", ind, num, st, nid[k, i], kd, l)
    if (kd == "call") line = line "  -> " attr[k, i, "run"]
    if (kd == "map") line = line "  -> " attr[k, i, "run"] ", per item"
    if (kd == "approval" && attr[k, i, "by"] != "") line = line "  by " attr[k, i, "by"]
    if (attr[k, i, "when"] != "") line = line "  when " attr[k, i, "when"]
    sub(/ +$/, "", line)
    return line
}
