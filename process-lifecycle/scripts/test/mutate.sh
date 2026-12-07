#!/usr/bin/env bash
# mutate.sh — proof that the suites can fail: break the code one way at a time, in a copy, and expect a
# suite to go red. Not part of all.sh (it runs the suites itself, many times). Run after changing code
# or tests:   bash process-lifecycle/scripts/test/mutate.sh
# Prints `killed` or `SURVIVED` per mutation; exit 1 when any survives.
src="$(cd "$(dirname "$0")/../.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
survived=0

# replace <file> <old> <new> — literal, first occurrence; fails when <old> is absent. No backslashes
# in <old>/<new>: awk -v would read them as escapes.
replace() {
    awk -v old="$2" -v new="$3" '
        !done && (p = index($0, old)) { $0 = substr($0, 1, p - 1) new substr($0, p + length(old)); done = 1 }
        { print }
        END { exit !done }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

try() { # try <name> <script file> <old> <new>
    local m="$work/m"
    rm -rf "$m"; cp -R "$src" "$m"
    replace "$m/scripts/$2" "$3" "$4" || { echo "BROKEN    $1 (target not found in $2)"; survived=1; return; }
    local t red=0
    for t in "$m"/scripts/test/*.test.sh; do
        case "$t" in */standalone.test.sh) continue ;; esac
        bash "$t" > /dev/null 2>&1 || red=1
    done
    if [ "$red" = 1 ]; then echo "killed    $1"; else echo "SURVIVED  $1"; survived=1; fi
}

try "no cycle report"           lint.awk  'if (first) err(k, first'          'if (0) err(k, first'
try "outside coverage ignored"  lint.awk  '!covered[k, i] && !outside(k)'    '!covered[k, i]'
try "when-order dropped"        lint.awk  'if (!(r in A)) err'               'if (0) err'
try "approval size off"         lint.awk  'if (cnt > MAXAPPROVAL)'           'if (0)'
try "depth off"                 lint.awk  'if (!caller && d > MAXDEPTH)'     'if (0)'
try "fence not honoured"        parse.awk 'fence { if'                       'fence && 0 { if'
try "comment kept"              parse.awk 'sub(/[ ]+#.*$/, "", v)'           'v = v'
try "layers flat"               graph.awk 'lay[k, i] = m + 1;'               'lay[k, i] = 1;'
try "map child not expanded"    show.awk  'else proc(ind "      ", c)'       'else print ""'
try "dir keeps non-definitions" lib.sh    'if pl_is_definition "$f"; then'   'if true; then'
try "when = ignores value"      run.awk   'return has && (a "") == (V[t] "")' 'return has'
try "and read as or"           run.awk   'cur = cur && term(t'              'cur = cur || term(t'
try "default ignores answers"   run.awk   'if (condok(DC[j])) return'        'if (1) return'
try "default cond unchecked"    lint.awk  'if (DC[y] != "") checkcond'       'if (0) checkcond'
try "when never skips"          run.awk   'if (!whenok(i)) {'                'if (0) {'
try "retry counts nothing"      run.awk   '(fails[i] > n + 0)'               '(fails[i] > 0)'
try "record ignores needs"      run.awk   'if ((s = waiting(i)) != "") refuse' 'if (0) refuse'
try "any answer accepted"       run.awk   'if (!found) refuse(v'             'if (0) refuse(v'
try "run reads live defs"       process.sh 'pl_snapmap "$d/defs" "$files.map"' 'pl_snapmap "$(pl_defs_dir)" "$files.map"'
try "missing input accepted"    process.sh 'given "$name" "$@" ||'           'true ||'
try "map spawns one child"      run.awk   'for (j = 1; j <= m; j++) {'       'for (j = 1; j <= 1; j++) {'
try "item not passed"           run.awk   'v = (ins[y] == ev) ? items[j] :'  'v = (0) ? items[j] :'
try "parent done before kids"   run.awk   'if (s != "complete") return ""'   'if (0) return ""'
try "failed child ignored"      run.awk   'if (s == "failed") return'        'if (0) return'
try "child reads live defs"     process.sh 'cp -R "$1/defs" "$c/defs"'       'cp -R "$(pl_defs_dir)" "$c/defs"'
try "child-input unchecked"     lint.awk  'err(k, i, "run", "child-input"'   'if (0) err(k, i, "run", "child-input"'
try "map retry allowed"         lint.awk  'f ~ /^retry/)'                    'f ~ /^never/)'
try "until never passes"        run.awk   '(NOW "") >= due(i)'               '(NOW "") < due(i)'
try "from ignored"              run.awk   '!= "") return attr[K, i, "from"]' '!= "") return "user"'
try "waits not filtered"        process.sh '[ "$w" = "$who" ] || continue'   'true || continue'
try "check shell unchecked"     lint.awk  'if (c != "" && c ~'               'if (0 && c ~'
try "wait one-of unchecked"     lint.awk  'if ((u == "") == (c == ""))'      'if (0)'
try "reset does not cascade"    run.awk   'if (!(i in A)) continue'          'continue'
try "input change ignored"      run.awk   'fresh(x, "input " x)'             'x = x'
try "file change ignored"       run.awk   'fresh(x, inval[x])'               'x = x'
try "when not a use"            run.awk   'n = whenterms(attr[K, i, "when"], R, O, V, C)' 'n = 0'
try "no new generation"         run.awk   '(gen[i] > 1 ? ".g" gen[i] : "")'  '("")'
try "files not versioned"       process.sh '[ -f "$p/$v" ] || continue'      'continue'
try "redo of nothing accepted"  run.awk   'if (st[i] == "" && !nk[i]) refuse' 'if (0) refuse'
try "same value logged"         process.sh 'if [ "$v" = same ]; then'        'if false; then'
try "rejection not rework"      run.awk   'if ((i in A) && !accepts(j))'     'if (0)'
try "retry not rework"          run.awk   'out = (tfail[i] || nreset[i])'    'out = (nreset[i])'
try "up ignores rework"         ladder.awk 'if (oc[k, w[j]] != "clean") ok = 0' 'ok = ok'
try "level change ignored"      ladder.awk 'if ((lv[k, j] "") == cur) { c++' 'if (1) { c++'
try "down threshold off"        ladder.awk 'rew * 100 >= DOWN * c'           'rew * 100 >= 100 * c'
try "same ignores answers"      ladder.awk 'if ((vl[k, w[j]] "") != (vl[k, w[c - UP + 1]] "")) same = 0' 'same = same'
try "config ignored"            process.sh 'up="$(threshold ladderUp 5)"'    'up="5"'

try "bare run not in own lib"   graph.awk 'if (index(r, "/") == 0 && plib[k] != "")' 'if (0)'
try "full id ignores library"   graph.awk 'pid[k] = (plib[k] == "" ? "" : plib[k] "/") $4' 'pid[k] = $4'
try "no hint for bare id"       lint.awk  'elsewhere(attr[k, i, "run"]))'    '"")'
try "same-named libs allowed"   lib.sh    'pl_die "two libraries named'       'echo "two libraries named'
try "snapshot flattened"        process.sh 'mkdir -p "$TMPD/defs${lib:+/$lib}" && cp "$f" "$TMPD/defs${lib:+/$lib}/$name.md"' 'cp "$f" "$TMPD/defs/$name.md"'
try "snapshot read flat"        lib.sh    '*/*) rel="${rel%/*}" ;;'          '*/*) rel="" ;;'
try "connected lib writable"    process.sh '{ [ -z "$name" ] || v=never; }'  '{ :; }'
try "request for any step"     run.awk   'if (kd != "question" && kd != "approval") refuse' 'if (0) refuse'
try "request ignores readiness" run.awk   'if ((s = waiting(i)) != "") refuse(NODE " is not ready: it needs " s)' 'if (0) refuse(NODE)'
try "request covers nothing"    run.awk   'if (kd == "approval") covers(i)'  'if (0) covers(i)'
try "request without text"      run.awk   'for (j = a; j <= b; j++) { s = text' 'for (j = a; j < a; j++) { s = text'
try "via dropped"               process.sh '[ -z "$via" ] || by='            '[ -n "$via" ] || by='
try "exchange re-read"          process.sh 'grep -qF "via exchange $rel |" "$d/run.md" && continue' 'false && continue'
try "exchange unvalidated"      process.sh 'if ! msg="$(runawk "$d" check'   'if false && msg="$(runawk "$d" check'
try "approval as answer"        process.sh 'approval) ev=approve ;;'         'approval) ev=answer ;;'
try "waits ignores exchange"    process.sh '        pl_lock "$d"; settle "$d"; import_answers "$d"; pl_unlock "$d"' '        :'
try "request always rewritten"  process.sh 'if ! cmp -s "$TMPD/request" "$f"; then' 'if true; then'
try "wider contact layer wins"  process.sh '($1 "") == WHO && !(($2 "") in got)' '($1 "") == WHO'
try "user contacts skipped"     process.sh '"$f" user >> "$TMPD/layers"'     '"$f" user > /dev/null'
try "contact layers ignored"    process.sh 'pl_json_list "$proj/.process-lifecycle.json" contacts' 'true'
try "unknown contact passes"    process.sh 'passes the request on (L0)"; exit 1' 'passes the request on (L0)"; exit 0'
try "list string ignored"       lib.sh    'else if (match(s, /^[ ]*:[ ]*"/))' 'else if (0)'

try "reopen off"                run.awk   '&& (x = rekid(i)) != ""'          '&& 0'
try "reopen restarts the child" run.awk   'drop(i, why); split("", pend)'    'redone(i, why); split("", pend)'
try "parents not settled"       process.sh '[ -f "$d/run.md" ] || return 0'  'return 0'
try "rework outcome terminal"   run.awk   'st[i] = rework(i, lval[e]) ? "rework" : "approved"' 'st[i] = "approved"'
try "review reads the input"    run.awk   'if ((K SUBSEP x) in previewed) pend[x] = what' 'if (0) pend[x] = what'
try "reviewed ignored"          run.awk   '{ delete pend[x]; continue }'     '{ continue }'
try "redo leaves the review"    run.awk   'split("", pend)'                  'i = i'
try "waits misses a review"     run.awk   'if ((x = inorder[t]) in pend) print "user' 'if (0) print "user'
try "child checks its files"    process.sh '[ -z "$(pl_fm_key "$1/run.md" parent)" ] || return 0' 'true || return 0'
try "parents keep the review"   process.sh 'do logrow "$d" "$x" reviewed "$why" user; done' 'do :; done'
try "lint review off"           lint.awk  'for (j = 1; j <= n; j++) if (!((k SUBSEP tmp[j]) in pinput))' 'for (j = 1; j <= n; j++) if (0)'
try "lint rework off"           lint.awk  'if (attr[k, i, "rework"] != "") checkrework(k, i)' 'if (0) checkrework(k, i)'
try "request ignores ask"       run.awk   'if (attr[K, i, "ask"] != "") {'   'if (0) {'
try "lint ask off"              lint.awk  'if (attr[k, i, "ask"] != "" && kd' 'if (0 && kd'
try "keep without a previous answer" run.awk 'if (!(i in prev)) refuse'   'if (0) refuse'
try "same answer still rework"  run.awk   'nreset[i] > 0) nreset[i]--'       'nreset[i] > 0) i = i'
try "next hides the previous answer" run.awk 'if (i in prev) print'          'if (0) print'
try "keep any kind"             run.awk   'if (s != "question") refuse'      'if (0) refuse'
try "drop forgets the answer"   run.awk   'if (st[j] == "answered") prev[j] = val[j]' 'if (0) prev[j] = val[j]'
try "keep skips the check"      process.sh 'v="$(runawk "$d" check -v NODE="$id" -v EVENT=answer -v VALUE="$v")" || pl_die "$v"' 'v="$v"'
try "status not cut"            graph.awk 'if ((w = width(s)) > n) {'        'if (0) {'
try "cut counts bytes"          graph.awk 'if (!cont(substr(s, i, 1)) && ++w > n - 3) break' 'if (++w > n - 3) break'
try "width counts bytes"        graph.awk 'if (!cont(substr(s, i, 1))) w++'  'w++'

exit $survived
