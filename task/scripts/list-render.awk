# Renderer for list-tasks.sh. Reads one tab-separated stream:
#
#   #C  key    value                 configuration
#   #F  field  op     values         filter (op is = or ~)
#   #E  epic-name    task-id         epic index entry
#   #V  epic-name    task-id         render this epic as a group
#   <task-id>  <key>  <value>        task frontmatter record
#
# and prints the finished listing. Output shapes are the ones /task list
# documents: flat table, grouped table, epic group with its closed sub-tasks
# collapsed to a count, summary, and digest (one block per task).

function max(a, b)      { return a > b ? a : b }
function status_of(id,   s) { s = V[id, "status"]; return s == "" ? "proposed" : s }
function is_epic(id)    { return (V[id, "type"] == "epic" || V[id, "title"] ~ /^EPIC:/) }
function is_closed(id,   s) { s = status_of(id); return (s == "completed" || s == "rejected") }

# The Epic column never shows the epic-name code: an epic shows [Epic], a
# member shows its epic's task id, and an unresolvable name falls back to itself.
function epic_col(id,   e) {
    if (is_epic(id)) return "[Epic]"
    e = V[id, "epic"]
    if (e == "") return ""
    return (e in EIDX) ? EIDX[e] : e
}
function prank(p) {
    if (p == "critical") return 1
    if (p == "high")     return 2
    if (p == "medium")   return 3
    if (p == "low")      return 4
    return 5
}
function srank(s) {
    if (s == "in-progress") return 1
    if (s == "blocked")     return 2
    if (s == "approved")    return 3
    if (s == "proposed")    return 4
    if (s == "completed")   return 6
    if (s == "rejected")    return 7
    return 5
}
# A list field holds several values; `tags` is the only one. read-tasks.sh
# gives it in the canonical `["a", "b"]`, which splits on `", "`.
function is_list(f)     { return f == "tags" }
function listof(id, f, arr,   s) {
    s = V[id, f]
    if (s == "") return 0
    sub(/^\["/, "", s); sub(/"\]$/, "", s)
    return split(s, arr, /", "/)
}
# The date part of `created: YYYY-MM-DD HH:MM`; sort=created uses the whole value.
function created_col(id) { return substr(V[id, "created"], 1, 10) }
# Assignees (PLUG-138): everything below is inert unless list-tasks.sh sent `#C assignees`
# on. Ids compare lowercased, as whole strings with "" appended (never numerically).
function aon()          { return C["assignees"] == "unassigned" || C["assignees"] == "self" }
function asg(id)        { return tolower(V[id, "assignee"]) "" }
function ame()          { return tolower(C["me"]) "" }
# The default view hides another person's task: on, no assignee= filter, not an epic view.
function by_other(id)   { return adef && ame() != "" && asg(id) != "" && asg(id) != ame() }
# With the user's id unknown nothing is hidden; unassigned tasks come first instead.
function upre(id)       { return (adef && ame() == "") ? (asg(id) == "" ? "0" : "1") : "" }
function tags_col(id,   n, t, i, s) {
    n = listof(id, "tags", t); s = ""
    for (i = 1; i <= n; i++) s = s (i > 1 ? ", " : "") t[i]
    return s
}
# Filter values split on commas, except inside double quotes, which are dropped.
function fvals(s, arr,   i, c, e, q, n) {
    n = 0; e = ""; q = 0
    for (i = 1; i <= length(s) + 1; i++) {
        c = (i <= length(s)) ? substr(s, i, 1) : ","
        if (c == "\"") { q = !q; continue }
        if (c != "," || q) { e = e c; continue }
        arr[++n] = e; e = ""
    }
    return n
}
function matches(val, op, want) {
    if (op == "=") return val == want
    return val != "" && index(tolower(val), tolower(want)) > 0
}
# skip names a field whose filter the caller applies itself.
function passes(id, skip,   i, f, op, n, a, j, val, ok, nt, t, k) {
    for (i = 1; i <= nf; i++) {
        f = FF[i]; op = FO[i]; val = V[id, f]
        if (f == skip) continue
        n = fvals(FV[i], a); ok = 0
        if (is_list(f)) nt = listof(id, f, t)
        for (j = 1; j <= n; j++) {
            if (a[j] == "_")   { if (val == "") ok = 1 }
            else if (f == "assignee" && aon()) {
                # me and all are shorthands of = only; under ~ they are plain text.
                if (op == "=" && a[j] == "all") ok = 1
                else if (op == "=" && a[j] == "me") { if (val != "" && asg(id) == ame()) ok = 1 }
                else if (op == "=") { if (val != "" && asg(id) == (tolower(a[j]) "")) ok = 1 }
                else if (matches(val, op, a[j])) ok = 1
            }
            else if (is_list(f)) { for (k = 1; k <= nt; k++) if (matches(t[k], op, tolower(a[j]))) ok = 1 }
            else if (matches(val, op, a[j])) ok = 1
        }
        if (!ok) return 0
    }
    return 1
}
# Default order is priority then id; sort=<field> replaces the primary key.
# A field a task may lack is passed on as a value (`V[id, f] ""`), never as the element:
# gawk 5.3 aborts on reading an element a call created absent (PLUG-206).
function sortkey(id,   v) {
    if (C["sort"] != "") {
        v = V[id, C["sort"]]
        if (v == "") v = "~~~"
        return upre(id) v "|" id
    }
    return upre(id) prank(V[id, "priority"] "") "|" id
}
# Insertion sort — POSIX awk has no asort, and busybox awk has no sorting at all.
function ssort(arr, keys, n,   i, j, t, tk) {
    for (i = 2; i <= n; i++) {
        t = arr[i]; tk = keys[i]; j = i - 1
        while (j >= 1 && keys[j] > tk) { arr[j+1] = arr[j]; keys[j+1] = keys[j]; j-- }
        arr[j+1] = t; keys[j+1] = tk
    }
}
function out_text(s) { no++; OT[no] = "text"; OA[no] = s }
function out_row(id) { no++; OT[no] = "row";  OA[no] = id }
function pad(s, w,   r) { r = s; while (length(r) < w) r = r " "; return r }

function group_label(v, field) { return v == "" ? "(no " field ")" : v }
function group_hint(v, field) {
    if (v == "") v = "_"
    else if (v ~ /[ ,]/) v = "\"" v "\""
    return "/task list " field "=" v
}

BEGIN { FS = "\t" }
$1 == "#C" { C[$2] = $3; next }
$1 == "#F" { nf++; FF[nf] = $2; FO[nf] = $3; FV[nf] = $4; if ($2 == "assignee") hasaf = 1; next }
$1 == "#E" { EIDX[$2] = $3; next }
$1 == "#V" { nv++; VN[nv] = $2; VI[nv] = $3; next }
{
    if (!($1 in seen)) { seen[$1] = 1; ids[++nids] = $1 }
    V[$1, $2] = $3
}

END {
    expand = (C["all"] == "1" || C["statusfilter"] == "1")
    if (C["active"] != "") { n = split(C["active"], aa, ","); for (i = 1; i <= n; i++) ACT[aa[i]] = 1 }
    adef = (aon() && !hasaf && nv == 0)

    if (C["mode"] == "summary")      render_summary()
    else if (C["mode"] == "digest")  render_digest()
    else if (nv > 0)                 render_epics()
    else                             render_classic()
    if (nothers > 0) { out_text(""); out_text("+ " nothers " assigned to others — /task list assignee=all") }
    bad_statuses()

    print_out()
}

# A status outside the valid six is reported under every view, whatever the filters: a damaged file
# (one edit wrote `completed-progress` into three) must be seen at once (PLUG-192).
function bad_statuses(   k, n, s, i, first) {
    n = split(C["statuses"], SV, " "); if (n == 0) return
    for (k = 1; k <= n; k++) OKS[SV[k]] = 1
    first = 1
    for (i = 1; i <= nids; i++) {
        s = V[ids[i], "status"] ""
        if (s == "" || (s in OKS)) continue
        if (first) { out_text(""); first = 0 }
        out_text("! " ids[i] ": invalid status \"" s "\" (valid: " C["statuses"] ") — set-status.sh " ids[i] " <status>")
    }
}

# --- epic views -----------------------------------------------------------
function render_epics(   v, i, id, nopen, nclosed, ncomp, nrej, k, note, total) {
    for (v = 1; v <= nv; v++) {
        nopen = 0; nclosed = 0; ncomp = 0; nrej = 0
        for (i = 1; i <= nids; i++) {
            id = ids[i]
            if (id != VI[v] && V[id, "epic"] != VN[v]) continue
            if (!passes(id)) continue
            if (is_closed(id) && !expand) {
                nclosed++
                if (status_of(id) == "completed") ncomp++; else nrej++
                CL[nclosed] = id
                continue
            }
            nopen++
            OPEN[nopen] = id
            # The epic's own line sits above its sub-tasks; the rest go
            # in-progress -> blocked -> approved -> proposed, then priority.
            OPENK[nopen] = (id == VI[v] ? "0" : "1") srank(status_of(id)) sortkey(id)
        }
        ssort(OPEN, OPENK, nopen)
        total = nopen + nclosed
        if (v > 1) out_text("")
        out_text("── epic: " VN[v] " — " nopen " open / " total " total ──")
        for (i = 1; i <= nopen; i++) out_row(OPEN[i])
        if (nclosed > 0) {
            note = "✓ " nclosed " closed ("
            if (ncomp > 0 && nrej > 0)  note = note ncomp " completed, " nrej " rejected)"
            else if (nrej > 0)          note = note nrej " rejected)"
            else                        note = note ncomp " completed)"
            out_text("")
            out_text("  " note " — /task list " VI[v] " status=completed,rejected")
        }
    }
    if (C["noepic"] == "1") render_noepic()
    indent = 1
}

function render_noepic(   i, id, n, hidden) {
    n = 0
    for (i = 1; i <= nids; i++) {
        id = ids[i]
        if (V[id, "epic"] != "" || is_epic(id)) continue
        if (!passes(id)) continue
        if (is_closed(id) && !expand) continue
        n++; G[n] = id; GK[n] = sortkey(id)
    }
    if (n == 0) return
    ssort(G, GK, n)
    out_text("")
    out_text("── no epic (" n ") ──")
    hidden = 0
    for (i = 1; i <= n; i++) {
        if (i > 5) { hidden++; continue }
        out_row(G[i])
    }
    if (hidden > 0) { out_text(""); out_text("... and " hidden " more (use /task list epic=_)") }
}

# --- classic list ---------------------------------------------------------
function render_classic(   i, id, n, gf, gn, gname, j, hidden, cnt) {
    n = 0
    for (i = 1; i <= nids; i++) {
        id = ids[i]
        if (!passes(id)) continue
        if (is_closed(id) && !expand) continue
        if (by_other(id)) { nothers++; continue }
        n++; SEL[n] = id
    }
    if (n == 0) { out_text("No matching tasks."); return }

    gf = C["group"]
    if (gf == "" && n > 15) gf = "status"

    if (gf == "") {
        # Flat: by id, which is the classic shape, unless sort= asks otherwise.
        for (i = 1; i <= n; i++) SELK[i] = (C["sort"] == "" ? upre(SEL[i]) SEL[i] : sortkey(SEL[i]))
        ssort(SEL, SELK, n)
        showheader = 1
        for (i = 1; i <= n; i++) out_row(SEL[i])
        return
    }

    indent = 1
    if (gf == "status") hidestatus = 1
    gn = collect_groups(SEL, n, gf)
    for (j = 1; j <= gn; j++) {
        gname = GN[j]
        cnt = GC[gname]
        if (j > 1) out_text("")
        out_text("── " group_label(gname, gf) " (" cnt ") ──")
        hidden = 0
        for (i = 1; i <= cnt; i++) {
            if (i > 5) { hidden++; continue }
            out_row(GM[gname, i])
        }
        if (hidden > 0) {
            out_text("")
            out_text("... and " hidden " more (use " group_hint(gname, gf) ")")
        }
    }
}

# --- digest ---------------------------------------------------------------
# Membership of an epic view is applied here, as render_epics does, so an
# epic's own task is in its view although its `epic` field is empty.
function in_views(id,   v) {
    for (v = 1; v <= nv; v++) if (id == VI[v] || V[id, "epic"] == VN[v]) return 1
    if (C["noepic"] == "1" && V[id, "epic"] == "" && !is_epic(id)) return 1
    return 0
}
function render_digest(   i, id, n, line, e, t) {
    n = 0
    for (i = 1; i <= nids; i++) {
        id = ids[i]
        if (nv > 0) { if (!in_views(id) || !passes(id, "epic")) continue }
        else if (!passes(id)) continue
        if (is_closed(id) && !expand) continue
        if (by_other(id)) { nothers++; continue }
        n++; SEL[n] = id; SELK[n] = upre(id) id
    }
    if (n == 0) { out_text("No matching tasks."); return }
    ssort(SEL, SELK, n)
    for (i = 1; i <= n; i++) {
        id = SEL[i]
        if (i > 1) out_text("")
        line = id "  " status_of(id)
        if (V[id, "type"] != "")     line = line "  " V[id, "type"]
        if (V[id, "priority"] != "") line = line "  " V[id, "priority"]
        e = is_epic(id) ? V[id, "epic-name"] : V[id, "epic"]
        if (e != "")                 line = line "  epic: " e
        if ((t = created_col(id)) != "") line = line "  created: " t
        if ((t = tags_col(id)) != "") line = line "  tags: " t
        if (aon() && V[id, "assignee"] != "") line = line "  assignee: " V[id, "assignee"]
        out_text(line)
        out_text("  " V[id, "title"])
        if (V[id, "excerpt"] != "")  out_text("  " V[id, "excerpt"])
    }
}

# --- summary --------------------------------------------------------------
function render_summary(   i, id, n, gf, gn, j, gname, cnt, line, shown) {
    n = 0
    for (i = 1; i <= nids; i++) {
        id = ids[i]
        if (!passes(id)) continue
        if (is_closed(id) && !expand) continue
        if (by_other(id)) { nothers++; continue }
        n++; SEL[n] = id
    }
    gf = C["group"]; if (gf == "") gf = "status"
    gn = collect_groups(SEL, n, gf)
    total = 0
    for (j = 1; j <= gn; j++) {
        gname = GN[j]; cnt = GC[gname]
        line = "── " group_label(gname, gf) " (" cnt ") ── "
        shown = cnt > 5 ? 5 : cnt
        for (i = 1; i <= shown; i++) line = line GM[gname, i] (i < shown ? ", " : "")
        if (cnt > shown) line = line " +" (cnt - shown)
        out_text(line)
    }
    out_text("─────────────────")
    # n, not the sum of the groups: a task with two tags sits in two of them.
    out_text((expand ? "Total: " : "Total open: ") n)
}

# Buckets SEL[1..n] by field gf, sorted inside each bucket and between them.
# A list field puts a task in the bucket of each of its values.
function collect_groups(SEL, n, gf,   i, id, gname, gn, j, k, nt, t) {
    gn = 0
    for (i = 1; i <= n; i++) {
        id = SEL[i]
        if (is_list(gf)) nt = listof(id, gf, t)
        else { nt = 1; t[1] = V[id, gf] }
        if (nt == 0) { nt = 1; t[1] = "" }
        for (k = 1; k <= nt; k++) {
            gname = t[k]
            if (!(gname in GC)) { GC[gname] = 0; GN[++gn] = gname }
            GM[gname, ++GC[gname]] = id
        }
    }
    for (j = 1; j <= gn; j++) {
        gname = GN[j]
        for (k = 1; k <= GC[gname]; k++) { TMP[k] = GM[gname, k]; TMPK[k] = sortkey(GM[gname, k]) }
        ssort(TMP, TMPK, GC[gname])
        for (k = 1; k <= GC[gname]; k++) GM[gname, k] = TMP[k]
        # Status groups have a meaningful order; anything else sorts by name,
        # with the unset bucket last.
        GNK[j] = (gf == "status") ? srank(GN[j]) : (GN[j] == "" ? "~~~" : GN[j])
    }
    ssort(GN, GNK, gn)
    return gn
}

# --- printing -------------------------------------------------------------
function print_out(   i, id, wid, wst, wpr, wep, wtg, anyp, anye, anyt, anyc, wcr, anya, was, line, ind, mk, wmk) {
    wid = 2; wst = 6; wpr = 8; wep = 4; wtg = 4; wcr = 7; anyp = 0; anye = 0; anyt = 0; anyc = 0; wmk = 0
    anya = 0; was = 8
    for (i = 1; i <= no; i++) {
        if (OT[i] != "row") continue
        id = OA[i]
        wid = max(wid, length(id))
        wst = max(wst, length(status_of(id)))
        if (V[id, "priority"] != "") { anyp = 1; wpr = max(wpr, length(V[id, "priority"])) }
        if (epic_col(id) != "")      { anye = 1; wep = max(wep, length(epic_col(id))) }
        if (created_col(id) != "")   { anyc = 1; wcr = max(wcr, length(created_col(id))) }
        if (aon() && V[id, "assignee"] != "") { anya = 1; was = max(was, length(V[id, "assignee"])) }
        if (tags_col(id) != "")      { anyt = 1; wtg = max(wtg, length(tags_col(id))) }
    }
    if (C["active"] != "") wmk = 2
    ind = indent ? "  " : ""

    if (showheader) {
        line = ind
        if (wmk) line = line pad("", wmk)
        line = line pad("ID", wid + 2)
        if (anyc) line = line pad("Created", wcr + 2)
        if (anya) line = line pad("Assignee", was + 2)
        if (!hidestatus) line = line pad("Status", wst + 2)
        if (anyp) line = line pad("Priority", wpr + 2)
        if (anye) line = line pad("Epic", wep + 2)
        if (anyt) line = line pad("Tags", wtg + 2)
        line = line "Title"
        print line
    }
    for (i = 1; i <= no; i++) {
        if (OT[i] == "text") { line = OA[i]; sub(/[ \t]+$/, "", line); print line; continue }
        id = OA[i]
        mk = (id in ACT) ? "* " : "  "
        line = ind
        if (wmk) line = line mk
        line = line pad(id, wid + 2)
        if (anyc) line = line pad(created_col(id), wcr + 2)
        if (anya) line = line pad(V[id, "assignee"] "", was + 2)
        if (!hidestatus) line = line pad(status_of(id), wst + 2)
        if (anyp) line = line pad(V[id, "priority"] "", wpr + 2)
        if (anye) line = line pad(epic_col(id), wep + 2)
        if (anyt) line = line pad(tags_col(id), wtg + 2)
        line = line V[id, "title"]
        sub(/[ \t]+$/, "", line)
        print line
    }
}
