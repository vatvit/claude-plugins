#!/usr/bin/env bash
# lint.test.sh — every rule of references/format.md "What lint checks", one case each, plus the
# release fixtures as the clean case.
. "$(dirname "$0")/helpers.sh"

echo "lint: clean"
pl lint "$FIX/release"
check "L1 release fixtures: exit 0" 0 "$rc"
check "L1 release fixtures: no finding" "" "$(codes)"
check "L1 release fixtures: summary" "yes" "$(has 'lint: 0 errors, 0 warnings in 2 processes' "$out")"

echo "lint: files and frontmatter"
d=$(fresh nd); printf '# notes\nnot a process\n' > "$d/README.md"
cp "$FIX/release/"*.md "$d/"
pl lint "$d"
check "L2 a directory skips a non-definition" "0|" "$rc|$(codes)"
pl lint "$d/README.md"
check "L3 a file given by name must be a definition" "1|ERROR not-a-definition" "$rc|$(codes)"
pl lint "$d/missing.md"
check "L4 a missing path is an error" "1|yes" "$rc|$(has 'no such file' "$out")"

d=$(fresh fm); def "$d" a <<'EOF'
---
process: a
---

### x
kind: approval
by: user
EOF
pl lint "$d/a.md"
check "L5 version missing" "1|ERROR frontmatter" "$rc|$(codes)"

d=$(fresh id); def "$d" a <<'EOF'
---
process: A_b
version: 1
---

### Bad Id
kind: approval
by: user
EOF
pl lint "$d"
check "L6 bad process and node ids" "ERROR bad-id" "$(codes)"

d=$(fresh dp); for n in one two; do def "$d" "$n" <<'EOF'
---
process: same
version: 1
---

### x
kind: approval
by: user
EOF
done
pl lint "$d"
check "L7 two files, one process id" "ERROR dup-process" "$(codes)"

echo "lint: nodes"
d=$(fresh dn); def "$d" a <<'EOF'
---
process: a
version: 1
---

### x
kind: approval
by: user

### x
kind: approval
by: user
EOF
pl lint "$d"
check "L8 duplicate node" "ERROR dup-node" "$(codes)"
check "L8 reports the second one's line" "yes" "$(has 'a.md:10: ERROR dup-node x:' "$out")"

d=$(fresh kd); def "$d" a <<'EOF'
---
process: a
version: 1
---

### x
level: L0

### y
kind: task
level: L0

### z
kind: action
level: L9
needs: [x, y]

### w
kind: question
needs: [z]

### v
kind: approval
level: L2
by: user
needs: [w]
EOF
pl lint "$d"
check "L9 kind missing/unknown, level unknown/missing/approval not L0" "ERROR kind, ERROR level" "$(codes)"
check "L9 five findings" "5" "$(printf '%s\n' "$out" | grep -c 'ERROR')"

d=$(fresh ne); def "$d" a <<'EOF'
---
process: a
version: 1
inputs: [doc]
---

### x
kind: action
level: L4
run: make.sh
needs: [doc, ghost]
EOF
pl lint "$d"
check "L10 needs: input ok, unknown name not" "ERROR needs" "$(codes)"

d=$(fresh cy); def "$d" a <<'EOF'
---
process: a
version: 1
---

### x
kind: action
level: L4
run: x.sh
needs: [z]

### y
kind: action
level: L4
run: y.sh
needs: [x]

### z
kind: action
level: L4
run: z.sh
needs: [y]

### free
kind: action
level: L4
run: f.sh
EOF
pl lint "$d"
check "L11 cycle" "ERROR cycle" "$(codes)"
check "L11 cycle names its nodes, not the free one" "yes|no" "$(has 'x y z' "$out")|$(has 'free' "$out")"

echo "lint: conditions"
d=$(fresh wh); def "$d" a <<'EOF'
---
process: a
version: 1
inputs: [mode]
---

### q
kind: question
level: L0
options: yes | no

### act
kind: action
level: L4
run: a.sh

### j
kind: action
level: L4
run: j.sh
needs: [q]
when: the change is worth a line

### r
kind: action
level: L4
run: r.sh
needs: [act]
when: act = done

### v
kind: action
level: L4
run: v.sh
needs: [q]
when: q = maybe

### o
kind: action
level: L4
run: o.sh
when: q = yes

### ok
kind: action
level: L4
run: ok.sh
needs: [q]
when: q = yes and mode != fast or q = no
EOF
pl lint "$d"
check "L12 judgement, not-an-answer, bad value, unordered read" "ERROR when, ERROR when-order, ERROR when-ref, ERROR when-value" "$(codes)"
check "L12 the valid compound condition passes" "no" "$(has ' ok:' "$out")"
check "L12 four findings" "4" "$(printf '%s\n' "$out" | grep -c 'ERROR')"

echo "lint: call, map, approval, question"
d=$(fresh rn); def "$d" a <<'EOF'
---
process: a
version: 1
---

### c
kind: call

### c2
kind: call
run: nowhere

### m
kind: map
run: b

### s
kind: action
level: L4

### g
kind: approval
needs: [c, c2, m, s]
EOF
def "$d" b <<'EOF'
---
process: b
version: 1
---

### x
kind: approval
by: user
EOF
pl lint "$d"
check "L13 run missing/unknown, map without each, approval without by" "ERROR by, ERROR each, ERROR run" "$(codes)"
check "L13 three run findings" "3" "$(printf '%s\n' "$out" | grep -c 'ERROR run')"

d=$(fresh df); def "$d" a <<'EOF'
---
process: a
version: 1
---

### q
kind: question
level: L0
options: a | b
default: c
on-fail: retry 2

### r
kind: action
level: L4
run: r.sh
on-fail: sometimes
EOF
pl lint "$d"
check "L14 default not an option, bad on-fail; retry N ok" "ERROR default, ERROR on-fail" "$(codes)"

echo "lint: coverage"
d=$(fresh uc); def "$d" a <<'EOF'
---
process: a
version: 1
---

### draft
kind: action
level: L2

### sent
kind: action
level: L4
run: send.sh
needs: [draft]
EOF
pl lint "$d"
check "L15 an AI node with no approval after it" "1|ERROR uncovered" "$rc|$(codes)"

d=$(fresh cv); def "$d" child <<'EOF'
---
process: child
version: 1
inputs: [item]
---

### draft
kind: action
level: L2
EOF
def "$d" parent <<'EOF'
---
process: parent
version: 1
---

### items
kind: action
level: L4
run: list.sh

### each
kind: map
needs: [items]
run: child
each: item in items

### ok
kind: approval
needs: [each]
by: user
EOF
pl lint "$d"
check "L16 a child covered by an approval after its map" "0|" "$rc|$(codes)"
pl lint "$d/child.md"
check "L16 the same child alone is uncovered" "ERROR uncovered" "$(codes)"

echo "lint: warnings"
d=$(fresh wk); def "$d" a <<'EOF'
---
process: a
version: 1
---

### x
kind: approval
by: user
colour: blue
EOF
pl lint "$d"
check "L17 unknown key: warning, exit 0" "0|WARN key" "$rc|$(codes)"

d=$(fresh sz); {
    printf -- '---\nprocess: a\nversion: 1\n---\n'
    i=1; while [ $i -le 21 ]; do printf '\n### n%s\nkind: action\nlevel: L2\n' $i; i=$((i+1)); done
    printf '\n### ok\nkind: approval\nby: user\nneeds: ['
    i=1; while [ $i -le 21 ]; do printf 'n%s%s' $i "$([ $i -lt 21 ] && echo ', ')"; i=$((i+1)); done
    printf ']\n'
} > "$d/a.md"
pl lint "$d"
check "L18 an approval over 21 AI nodes" "0|WARN approval-size" "$rc|$(codes)"

d=$(fresh dpth); for p in p1 p2 p3 p4; do
    case $p in p1) n=p2 ;; p2) n=p3 ;; p3) n=p4 ;; p4) n="" ;; esac
    if [ -n "$n" ]; then
        printf -- '---\nprocess: %s\nversion: 1\n---\n\n### c\nkind: call\nrun: %s\n\n### ok\nkind: approval\nby: user\nneeds: [c]\n' "$p" "$n" > "$d/$p.md"
    else
        printf -- '---\nprocess: %s\nversion: 1\n---\n\n### ok\nkind: approval\nby: user\n' "$p" > "$d/$p.md"
    fi
done
pl lint "$d"
check "L19 four levels of call nesting" "0|WARN depth" "$rc|$(codes)"

d=$(fresh rc); for p in ra rb; do
    n=rb; [ $p = rb ] && n=ra
    printf -- '---\nprocess: %s\nversion: 1\n---\n\n### c\nkind: call\nrun: %s\n\n### ok\nkind: approval\nby: user\nneeds: [c]\n' "$p" "$n" > "$d/$p.md"
done
pl lint "$d"
check "L20 processes calling each other" "WARN recursion" "$(codes)"

echo "lint: parsing"
d=$(fresh ps); def "$d" a <<'EOF'
---
process: a
version: 1
---

### x
kind: approval     # a comment
by: user
The instruction may show an example:

```markdown
### not-a-node
kind: nonsense
```

done: this line is instruction text, not a key
EOF
pl lint "$d"
check "L21 comments stripped, fenced ### ignored, keys end at text" "0|" "$rc|$(codes)"

echo "lint: a default that depends on answers"
d=$(fresh dfc); def "$d" a <<'EOF'
---
process: a
version: 1
---
### breaking
kind: question
level: L0
options: yes | no

### bump
kind: question
level: L0
needs: [breaking]
options: patch | minor | major
default: major if breaking = yes; minor
EOF
pl lint "$d"
check "L22 a conditional default with a fallback is clean" "0|" "$rc|$(codes)"

d=$(fresh dfb); def "$d" a <<'EOF'
---
process: a
version: 1
---
### breaking
kind: question
level: L0
options: yes | no

### other
kind: question
level: L0

### bump
kind: question
level: L0
needs: [other]
options: patch | minor | major
default: huge if breaking = maybe; minor if breaking = yes and; patch
EOF
pl lint "$d"
check "L23 a default's value and conditions are checked like when" "1|ERROR default, ERROR when, ERROR when-order, ERROR when-value" "$rc|$(codes)"
check "L23 the message names the default" "yes" "$(has 'in default' "$out")"

echo "lint: what a child run is given"
d=$(fresh ci); def "$d" kid <<'EOF'
---
process: kid
version: 1
inputs: [item, change, mood]
---
### ok
kind: approval
by: user
EOF
def "$d" a <<'EOF'
---
process: a
version: 1
inputs: [change]
---
### items
kind: question
level: L0

### mood
kind: question
level: L0

### m1
kind: map
needs: [items, mood]
run: kid
each: item in items
on-fail: escalate

### m2
kind: map
needs: [items]
run: kid
each: nope in items

### m3
kind: map
needs: [mood]
run: kid
each: item in items

### c
kind: call
run: kid
on-fail: retry 2

### ok
kind: approval
needs: [m1, m2, m3, c]
by: user
EOF
pl lint "$d"
check "L24 m1 clean; m2 item not an input; m3 list not needed; c missing inputs, retry" "ERROR child-input, ERROR each, ERROR on-fail" "$(codes)"
check "L24 m1 has no finding" "no" "$(has ' m1:' "$out")"
check "L24 two each findings, four child-input" "2|4" "$(printf '%s\n' "$out" | grep -c 'ERROR each')|$(printf '%s\n' "$out" | grep -c 'ERROR child-input')"

echo "lint: waits"
d=$(fresh wt); def "$d" a <<'EOF'
---
process: a
version: 1
---
### ok1
kind: wait
until: 2026-12-31

### ok2
kind: wait
until: 2026-12-31 18:30

### ok3
kind: wait
check: scripts/ready.sh staging --quiet

### none
kind: wait

### both
kind: wait
until: 2026-12-31
check: x.sh

### baddate
kind: wait
until: next friday

### shell
kind: wait
check: x.sh; rm -rf /

### asked
kind: question
level: L0
from: alice

### act
kind: action
level: L4
run: y.sh
from: alice

### ok
kind: approval
needs: [ok1, ok2, ok3, none, both, baddate, shell, asked, act]
by: bob
EOF
pl lint "$d"
check "L25 wait needs one of until/check; dates; no shell in check; from only on a question" "1|ERROR check, ERROR from, ERROR until, ERROR wait" "$rc|$(codes)"
check "L25 the valid waits and the question from someone pass" "no|no|no|no" "$(has ' ok1:' "$out")|$(has ' ok2:' "$out")|$(has ' ok3:' "$out")|$(has ' asked:' "$out")"
check "L25 two wait findings" "2" "$(printf '%s\n' "$out" | grep -c 'ERROR wait')"

summary
