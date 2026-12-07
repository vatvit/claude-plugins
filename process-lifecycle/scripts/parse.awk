# parse.awk — process definition files → tab-separated records. The only reader of the markdown;
# the format is references/format.md.
#
#   P  file line process version inputs outputs review   a file whose frontmatter names a process
#   F  file line                                    a file whose frontmatter names none
#   N  file line process node                       a `### <id>` heading
#   A  file line process node key value             a key line of the node above
#   T  file line process node text                  a line of the node's instruction (fences included)
#
# Values are trimmed, a ` # comment` is dropped, tabs become spaces.

BEGIN { OFS = "\t" }

function clean(v) {
    gsub(/\t/, " ", v)
    sub(/[ ]+#.*$/, "", v)
    sub(/^[ ]+/, "", v); sub(/[ ]+$/, "", v)
    return v
}

function close_frontmatter() {
    if (proc == "") { print "F", file, 1; skip = 1 }
    else print "P", file, pline, proc, ver, ins, outs, revs
}

FNR == 1 {
    if (fm) close_frontmatter()   # the previous file never closed its frontmatter
    file = FILENAME; fm = 0; skip = 0; fence = 0; node = ""; inkeys = 0
    proc = ""; ver = ""; ins = ""; outs = ""; revs = ""; pline = 1
    if ($0 == "---") { fm = 1; next }
    print "F", file, 1; skip = 1; next
}

skip { next }

fm {
    if ($0 == "---") { fm = 0; close_frontmatter(); next }
    if (match($0, /^[a-z][a-z0-9-]*:/)) {
        k = substr($0, 1, RLENGTH - 1); v = clean(substr($0, RLENGTH + 1))
        if (k == "process") { proc = v; pline = FNR }
        else if (k == "version") ver = v
        else if (k == "inputs") ins = v
        else if (k == "outputs") outs = v
        else if (k == "review") revs = v
    }
    next
}

function text(s) { gsub(/\t/, " ", s); print "T", file, FNR, proc, node, s }

/^```/ { fence = !fence; inkeys = 0; if (node != "") text($0); next }
fence { if (node != "") text($0); next }

/^### / {
    node = clean(substr($0, 5)); inkeys = 1
    print "N", file, FNR, proc, node
    next
}

/^##? / { node = ""; inkeys = 0; next }

inkeys && node != "" && match($0, /^[a-z][a-z0-9-]*:/) {
    print "A", file, FNR, proc, node, substr($0, 1, RLENGTH - 1), clean(substr($0, RLENGTH + 1))
    next
}

{ inkeys = 0; if (node != "") text($0) }

END { if (fm) close_frontmatter() }
