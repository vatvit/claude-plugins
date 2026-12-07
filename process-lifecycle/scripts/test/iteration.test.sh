#!/usr/bin/env bash
# iteration.test.sh — re-work driven by new information: a redo inside a child run reaches its parents and
# resumes the child; an approval outcome that means another round, and a changed input that is reviewed
# rather than read, wait for the user to choose where rework starts.
. "$(dirname "$0")/helpers.sh"

at() { local p="$1"; shift; out="$(cd "$p" && CLAUDE_PROJECT_DIR="$p" bash "$S/process.sh" "$@" 2>&1)"; rc=$?; }
runid() { printf '%s\n' "$out" | sed -n 's/^run: //p' | head -1; }
rowis() { printf '%s\n' "$out" | grep -E "^ +[0-9]*\.? +$1 +$2 " > /dev/null && echo yes || echo no; }   # rowis <state> <node>
logof() { cat "$p/.process-lifecycle/runs/$1/run.md"; }

echo "iteration: redo through a call"
p=$(fresh through); mkdir -p "$p/processes"
def "$p/processes" kid <<'EOF'
---
process: kid
version: 1
---
### a
kind: action
level: L2

### b
kind: action
level: L2
needs: [a]

### fine
kind: approval
needs: [b]
by: user
EOF
def "$p/processes" mid <<'EOF'
---
process: mid
version: 1
---
### go
kind: call
run: kid

### after
kind: action
level: L2
needs: [go]

### ok
kind: approval
needs: [after]
by: user
EOF
def "$p/processes" top <<'EOF'
---
process: top
version: 1
---
### m
kind: call
run: mid

### last
kind: approval
needs: [m]
by: user
EOF
at "$p" start mid; r=$(runid)
at "$p" record "$r.go" a done; at "$p" record "$r.go" b done; at "$p" record "$r.go" fine approve
at "$p" next "$r"; at "$p" record "$r" after done; at "$p" record "$r" ok approve
at "$p" next "$r"
check "I0 the run is complete before the redo" "yes" "$(has 'state: complete' "$out")"
at "$p" redo "$r.go" b "new information"
check "I1 the redo is accepted in the child" "0" "$rc"
at "$p" status "$r"
check "I1 the parent's call runs again and what it built goes stale" "yes|yes|yes" \
    "$(has 'state: running' "$out")|$(rowis 'open, stale' after)|$(rowis 'open, stale' ok)"
at "$p" next "$r"
check "I1 the child is resumed, not restarted" "yes|no" "$(has "$r.go (running)" "$out")|$(has "$r.go.g2" "$out")"
at "$p" status "$r.go"
check "I1 in the child only the step and what follows are reworked" "yes|yes" "$(rowis done a)|$(rowis 'ready, stale' b)"
check "I1 the parent logs why its call runs again" "yes" "$(has '| go | reopen |' "$(logof "$r")")"
at "$p" record "$r.go" b done; at "$p" record "$r.go" fine approve
at "$p" next "$r"
check "I2 the resumed child finishes the call again" "yes" "$(has 'ready after (action L2) — stale' "$out")"

at "$p" start top; t=$(runid)
at "$p" next "$t.m"
at "$p" record "$t.m.go" a done; at "$p" record "$t.m.go" b done; at "$p" record "$t.m.go" fine approve
at "$p" next "$t.m"; at "$p" record "$t.m" after done; at "$p" record "$t.m" ok approve
at "$p" next "$t"; at "$p" record "$t" last approve
at "$p" redo "$t.m.go" a
check "I3 a redo two levels down is logged in every parent at once" "yes|yes" \
    "$(has '| go | reopen |' "$(logof "$t.m")")|$(has '| m | reopen |' "$(logof "$t")")"
at "$p" next "$t"
check "I3 the top run is running again" "yes|yes" "$(has 'state: running' "$out")|$(has "$t.m (running)" "$out")"

echo "iteration: an outcome that means another round"
p=$(fresh round); mkdir -p "$p/processes"
def "$p/processes" offer <<'EOF'
---
process: offer
version: 1
---
### draft
kind: action
level: L2

### send
kind: action
level: L2
needs: [draft]

### gate
kind: approval
needs: [send]
by: client
options: accepted | changes | declined
rework: changes

### handover
kind: action
level: L0
needs: [gate]
when: gate = accepted
EOF
at "$p" start offer; r=$(runid)
at "$p" record "$r" draft done; at "$p" record "$r" send done
at "$p" record "$r" gate approve changes --by client
at "$p" next "$r"
check "I4 a rework outcome leaves the run waiting for the user, not complete" "yes|no|yes" \
    "$(has 'state: rework' "$out")|$(has 'complete' "$out")|$(has 'rework gate (approval L0, by client) = changes — choose where rework starts: redo' "$out")"
check "I4 it lists what the approval covers, as the candidates" "yes" "$(has 'covers: draft done, send done' "$out")"
check "I4 what needs the approval waits" "no" "$(has 'handover' "$out")"
at "$p" waits user
check "I4 waits shows it for the user" "yes" "$(has "user: $r gate" "$out")"
at "$p" runs
check "I4 runs shows the state" "yes" "$(has 'rework' "$out")"
at "$p" redo "$r" send "the client wants a shorter offer"
at "$p" status "$r"
check "I5 a redo above it clears the rework" "yes|yes|yes" "$(has 'state: running' "$out")|$(rowis 'ready, stale' send)|$(rowis 'open, stale' gate)"
at "$p" record "$r" send done
at "$p" record "$r" gate approve changes --by client
at "$p" record "$r" gate approve declined --by client
check "I6 another outcome may be recorded instead" "0" "$rc"
at "$p" next "$r"
check "I6 then the run ends as usual" "yes" "$(has 'state: complete' "$out")"

echo "iteration: an input that is reviewed, not read"
p=$(fresh review); mkdir -p "$p/processes"; echo "CI-01" > "$p/inputs.md"
def "$p/processes" kid <<'EOF'
---
process: kid
version: 1
inputs: [notes]
---
### x
kind: action
level: L2
needs: [notes]

### fine
kind: approval
needs: [x]
by: user
EOF
def "$p/processes" pre <<'EOF'
---
process: pre
version: 1
inputs: [notes]
review: [notes]
---
### profile
kind: action
level: L2
needs: [notes]

### work
kind: call
needs: [profile, notes]
run: kid

### ok
kind: approval
needs: [work]
by: user
EOF
at "$p" start pre notes=inputs.md; r=$(runid)
at "$p" record "$r" profile done; at "$p" next "$r"
at "$p" record "$r.work" x done; at "$p" record "$r.work" fine approve
at "$p" record "$r" ok approve
echo "CI-02" >> "$p/inputs.md"
at "$p" next "$r"
check "I7 a changed reviewed input waits for the user" "yes|yes" \
    "$(has 'state: rework' "$out")|$(has 'rework notes changed (inputs.md) — choose where rework starts: redo' "$out")"
at "$p" status "$r"
check "I7 nothing goes stale by itself" "yes|yes" "$(rowis done profile)|$(rowis approve:accepted ok)"
at "$p" waits
check "I7 waits shows it for the user" "yes" "$(has "user: $r notes" "$out")"
check "I8 a child run does not check its file inputs: its parent does" "0" "$(grep -c '| notes | version |' "$p/.process-lifecycle/runs/$r.work/run.md")"
at "$p" reviewed "$r" notes "a typo only"
check "I9 reviewed: the change needs no rework" "0|yes" "$rc|$(has '| notes | reviewed | a typo only | user |' "$(logof "$r")")"
at "$p" next "$r"
check "I9 the run is complete again, nothing redone" "yes" "$(has 'state: complete' "$out")"
at "$p" reviewed "$r" notes
check "I9 nothing to review is refused" "1|yes" "$rc|$(has 'no change of notes' "$out")"
echo "CI-03" >> "$p/inputs.md"
at "$p" next "$r"
at "$p" redo "$r.work" x "CI-03"
at "$p" status "$r"
check "I10 a redo, here or in a child, is the choice: the change is settled" "yes|yes|yes" \
    "$(has 'state: running' "$out")|$(rowis done profile)|$(rowis 'open, stale' ok)"

at "$p" record "$r.work" x done
echo "CI-04" >> "$p/inputs.md"
at "$p" next "$r"
at "$p" redo "$r.work" x "CI-04"
at "$p" next "$r"
check "I12 a redo in a child whose call is still running settles the parent's change too" "yes|yes" \
    "$(has 'state: running' "$out")|$(has '| notes | reviewed | redo in '"$r.work"' x: CI-04 | user |' "$(logof "$r")")"

echo "CI-05" >> "$p/inputs.md"
at "$p" next "$r"
at "$p" redo "$r" profile "CI-05"
at "$p" next "$r"
check "I13 a redo in the run itself is the choice too: nothing left to review" "yes|no" \
    "$(has 'state: running' "$out")|$(has 'rework notes changed' "$out")"

echo "iteration: keep a stale answer"
p=$(fresh keep); mkdir -p "$p/processes"; echo "v1" > "$p/notes.md"
def "$p/processes" prof <<'EOF'
---
process: prof
version: 1
inputs: [notes]
---
### size
kind: question
level: L1
needs: [notes]
options: s | m | l

### ux
kind: question
level: L1
needs: [size]
options: yes | no

### extra
kind: question
level: L0
needs: [notes, size]
when: size = l

### plan
kind: action
level: L0
needs: [ux, extra]

### ok
kind: approval
needs: [plan]
by: user
EOF
at "$p" start prof notes=notes.md; r=$(runid)
at "$p" record "$r" size answer m; at "$p" record "$r" ux answer no
at "$p" keep "$r" ux
check "K1 a step that is not stale keeps nothing" "1|yes" "$rc|$(has 'ux is already answered' "$out")"
echo "v2" >> "$p/notes.md"
at "$p" next "$r"
check "K2 next shows the previous answer of a stale question" "yes" "$(has 'previous answer: m' "$out")"
at "$p" keep "$r" ux
check "K6 keep is checked as any answer: a step whose needs are open is refused" "1|yes" "$rc|$(has 'ux is not ready: it needs size' "$out")"
at "$p" keep "$r" size ux
check "K3 keep re-records the previous answers, several in one call, in order" "0|yes|yes" \
    "$rc|$(has '| size | answer | m |' "$(logof "$r")")|$(has '| ux | answer | no |' "$(logof "$r")")"
at "$p" status "$r"
check "K3 they count as answers" "yes|yes" "$(rowis answer:m size)|$(rowis answer:no ux)"
at "$p" record "$r" plan done
echo "v3" >> "$p/notes.md"
at "$p" next "$r"
at "$p" keep "$r" plan
check "K4 only a question's answer is kept" "1|yes" "$rc|$(has 'only a question' "$out")"
at "$p" record "$r" size answer l
at "$p" keep "$r" extra
check "K4 a step that never had an answer has nothing to keep" "1|yes" "$rc|$(has 'extra has no previous answer' "$out")"
at "$p" keep "$r" ux
at "$p" record "$r" extra answer e; at "$p" record "$r" plan done; at "$p" record "$r" ok approve
printf '{ "ladderUp": "1", "ladderMin": "1", "ladderDown": "100" }\n' > "$p/.process-lifecycle.json"
at "$p" ladder
check "K5 telemetry: a kept answer is clean, a changed one is rework" "yes|yes" \
    "$(has 'up: prof ux L1' "$out")|$(has 'down: prof size L1' "$out")"

echo "iteration: lint"
p=$(fresh lint); mkdir -p "$p/processes"
def "$p/processes" bad <<'EOF'
---
process: bad
version: 1
inputs: [a]
review: [b]
---
### q
kind: question
level: L0
rework: x

### gate
kind: approval
needs: [q]
by: user
options: yes | no
rework: maybe

### free
kind: approval
needs: [q]
by: user
rework: changes
EOF
at "$p" lint
check "I11 review names inputs; rework is on an approval, among its options" "ERROR review, ERROR rework" "$(codes)"
check "I11 every finding is reported" "4" "$(printf '%s\n' "$out" | grep -c 'ERROR')"

summary
