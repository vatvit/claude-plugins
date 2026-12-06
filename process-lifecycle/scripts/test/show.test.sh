#!/usr/bin/env bash
# show.test.sh — the derived order: layers from `needs`, children of call/map expanded.
. "$(dirname "$0")/helpers.sh"

# row <indent> <num> <id> <kind> <level> [extra...] — one expected line, laid out as show lays it out.
row() {
    local ind="$1" num="$2" id="$3" kind="$4" lvl="$5" line e; shift 5
    line="$(printf '%s  %s%-16s %-8s %-2s' "$ind" "$num" "$id" "$kind" "$lvl")"
    for e in "$@"; do line="$line  $e"; done
    printf '%s\n' "$line" | sed 's/ *$//'
}
C="      "   # a child's indent

expected="$(
    echo "plugin-release 0.1"
    row "" " 1. " plugins question L2
    row "" " 2. " each map "" "-> plugin-release-one, per item"
    echo "${C}plugin-release-one 0.1"
    row "$C" " 1. " bump question L2
    row "$C" "    " tests action L4
    row "$C" "    " standalone action L4
    row "$C" "    " purpose-changed question L2
    row "$C" "    " keywords action L2
    row "$C" "    " triggers action L2
    row "$C" "    " readme-worthy question L2
    row "$C" "    " project-action question L2
    row "$C" " 2. " version action L2
    row "$C" "    " description action L2 "when purpose-changed = yes"
    row "$C" "    " root-readme action L2 "when readme-worthy = yes"
    row "$C" "    " upgrading action L2 "when bump = major or project-action = yes"
    row "$C" " 3. " check action L4
    row "" " 3. " approve approval L0 "by user"
    row "" " 4. " commit action L2 "when approve = accepted"
    row "" " 5. " push approval L0 "by user"
)"

echo "show"
pl show plugin-release "$FIX/release"
check "S1 exit 0" 0 "$rc"
check "S1 release: layers, map expanded" "$expected" "$out"

pl show plugin-release-one "$FIX/release"
check "S2 a child shown on its own starts at column 0" "plugin-release-one 0.1" "$(printf '%s\n' "$out" | head -1)"

pl show plugin-release "$FIX/release/plugin-release.md"
check "S3 a child not given is named, not expanded" "yes" "$(has "${C}plugin-release-one (not given)" "$out")"

pl show nothing "$FIX/release"
check "S4 an unknown process: exit 1" "1|yes" "$rc|$(has 'no process nothing' "$out")"

d=$(fresh rc); for p in ra rb; do
    n=rb; [ $p = rb ] && n=ra
    printf -- '---\nprocess: %s\nversion: 1\n---\n\n### c\nkind: call\nrun: %s\n' "$p" "$n" > "$d/$p.md"
done
pl show ra "$d"
check "S5 recursion stops at the repeat" "yes|0" "$(has "ra (recursive)" "$out")|$rc"

d=$(fresh cy); def "$d" a <<'EOF'
---
process: a
version: 1
---

### x
kind: action
level: L4
needs: [y]

### y
kind: action
level: L4
needs: [x]

### z
kind: action
level: L4
EOF
pl show a "$d"
check "S6 nodes in a cycle are listed apart" "$(row "" " 1. " z action L4)
$(row "" " ?. " x action L4)
$(row "" "    " y action L4)" "$(printf '%s\n' "$out" | tail -3)"

summary
