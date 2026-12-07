#!/usr/bin/env bash
# run.test.sh — a run of a process: start (inputs, snapshot), next (readiness, auto-skip by `when`),
# record (validation), status, runs; the run file alone is enough to resume.
. "$(dirname "$0")/helpers.sh"

# bare — a fresh project with the release definitions in processes/, as they are; prints its path.
bare() { local p; p=$(fresh "$1"); mkdir -p "$p/processes"; cp "$FIX/release/"*.md "$p/processes/"; echo "$p"; }
# project — the same, the sub-process given an approval of its own so it can be started alone.
project() {
    local p; p=$(bare "$1")
    printf '\n### sign-off\nkind: approval\nneeds: [check, tests, standalone, keywords, triggers, root-readme]\nby: user\n' \
        >> "$p/processes/plugin-release-one.md"
    echo "$p"
}
# at <project> <args...> — run process.sh with that project as the project dir.
at() { local p="$1"; shift; out="$(cd "$p" && CLAUDE_PROJECT_DIR="$p" bash "$S/process.sh" "$@" 2>&1)"; rc=$?; }
# finish <run> — drive one plugin-release-one run to complete (bump major, nothing else to change).
finish() {
    local n
    for n in bump:major purpose-changed:no readme-worthy:no project-action:no; do at "$p" record "$1" "${n%%:*}" answer "${n#*:}"; done
    for n in tests standalone version keywords triggers upgrading check; do at "$p" record "$1" "$n" done; done
}
# rowis <state> <id> — yes when status (in $out) shows that step in that state.
rowis() { printf '%s\n' "$out" | grep -Eq " $1 +$2 " && echo yes || echo no; }
runid() { printf '%s\n' "$out" | sed -n 's/^run: //p' | head -1; }

echo "run: start"
p=$(project st)
at "$p" start plugin-release-one plugin=crew change=abc123
check "R1 start: exit 0" 0 "$rc"
r=$(runid)
check "R1 the run id names the process" "yes" "$(has plugin-release-one- "$r")"
d="$p/.process-lifecycle/runs/$r"
check "R1 run.md and a snapshot of the definition" "yes|yes" "$([ -f "$d/run.md" ] && echo yes)|$([ -f "$d/defs/plugin-release-one.md" ] && echo yes)"
check "R1 inputs are logged" "yes|yes" "$(has '| plugin | input | crew |' "$(cat "$d/run.md")")|$(has '| change | input | abc123 |' "$(cat "$d/run.md")")"

at "$p" start plugin-release plugin=x change=y
check "R2 an unknown input is refused" "1|yes" "$rc|$(has 'plugin is not an input' "$out")"
at "$p" start plugin-release-one plugin=crew
check "R2 a missing input is refused" "1|yes" "$rc|$(has 'input change' "$out")"
at "$p" start nothing
check "R2 an unknown process is refused" "1|yes" "$rc|$(has 'no process nothing' "$out")"
at "$p" start plugin-release change=y
check "R2 the parent copies its map child too" "0|yes" "$rc|$([ -f "$p/.process-lifecycle/runs/$(runid)/defs/plugin-release-one.md" ] && echo yes)"
b=$(bare alone)
at "$b" start plugin-release-one plugin=crew change=abc
check "R2 a sub-process with no approval of its own is not started alone" "1|yes" "$rc|$(has 'start the process that calls it' "$out")"
b=$(project bad); printf '\n### broken\nkind: nonsense\n' >> "$b/processes/plugin-release-one.md"
at "$b" start plugin-release-one plugin=crew change=abc
check "R2 a definition lint rejects is not started" "1|yes" "$rc|$(has 'ERROR kind' "$out")"

echo "run: next and record"
at "$p" next "$r"
check "R3 the first layer is ready" "yes|yes|yes" "$(has 'ready bump (question L2)' "$out")|$(has 'ready tests (action L4)' "$out")|$(has 'ready project-action (question L2)' "$out")"
check "R3 a node whose need is open is not" "no" "$(has 'ready version' "$out")"
check "R3 a question shows its options, default and instruction" "yes|yes|yes" "$(has 'options: patch | minor | major' "$out")|$(has 'default: minor' "$out")|$(has '> Which version jump?' "$out")"
check "R3 the inputs are shown" "yes" "$(has 'inputs: plugin=crew, change=abc123' "$out")"

at "$p" record "$r" version done
check "R4 a node that is not ready is refused" "1|yes" "$rc|$(has 'not ready' "$out")"
at "$p" record "$r" bump answer huge
check "R5 an answer outside the options is refused" "1|yes" "$rc|$(has 'not one of' "$out")"
at "$p" record "$r" tests answer yes
check "R5 an action takes done or fail, not answer" "1|yes" "$rc|$(has 'done or fail' "$out")"
at "$p" record "$r" keywords done 'a | b'
check "R11 a value with | is refused" "1|yes" "$rc|$(has '|' "$out")"
at "$p" record "$r" bump answer major --by user
check "R4 an answer is recorded" "0|yes" "$rc|$(has '| bump | answer | major | user |' "$(cat "$d/run.md")")"
at "$p" record "$r" bump answer minor
check "R4 a node is recorded once" "1|yes" "$rc|$(has 'already' "$out")"
at "$p" next "$r"
check "R4 recording opens what needed it" "yes" "$(has 'ready version (action L2)' "$out")"

echo "run: when"
at "$p" record "$r" purpose-changed answer no
at "$p" next "$r"
check "R6 a false condition skips the node" "no|yes" "$(has 'ready description' "$out")|$(has '| description | skip |' "$(cat "$d/run.md")")"
at "$p" record "$r" project-action answer no
at "$p" next "$r"
check "R6 an or-condition with a true term runs" "yes" "$(has 'ready upgrading' "$out")"

echo "run: pinned, status, resume"
printf '\n### extra\nkind: action\nlevel: L4\nrun: x.sh\n' >> "$p/processes/plugin-release-one.md"
at "$p" next "$r"
check "R8 a later edit of the definition does not reach the run" "no" "$(has 'extra' "$out")"

for n in tests standalone version keywords triggers upgrading; do at "$p" record "$r" "$n" done; done
at "$p" record "$r" readme-worthy answer no
at "$p" next "$r"
check "R7 the last node becomes ready" "yes" "$(has 'ready check (action L4)' "$out")"
at "$p" record "$r" check done
at "$p" next "$r"
check "R7 the sign-off waits for the user" "yes" "$(has 'ready sign-off (approval L0, by user)' "$out")"
at "$p" record "$r" sign-off approve --by user
check "R7 an approval with no options is accepted" "yes" "$(has '| sign-off | approve | accepted | user |' "$(cat "$d/run.md")")"
at "$p" status "$r"
check "R7 every node terminal: complete" "yes" "$(has 'state: complete' "$out")"
check "R7 status shows answers and skips" "yes|yes" "$(has 'answer:major' "$out")|$(has 'skipped' "$out")"
at "$p" next "$r"
check "R7 next on a complete run says so" "yes" "$(has 'complete' "$out")"

rm -rf "$p/processes"
at "$p" status "$r"
check "R9 the run directory alone is enough" "0|yes" "$rc|$(has 'state: complete' "$out")"

echo "run: failure, approval, runs"
p=$(project fl)
at "$p" start plugin-release-one plugin=crew change=abc; r=$(runid)
at "$p" record "$r" tests fail "suite red"
at "$p" status "$r"
check "R10 on-fail fail: the run fails" "yes" "$(has 'state: failed' "$out")"
at "$p" next "$r"
check "R10 next names the failed node" "yes" "$(has 'failed: tests' "$out")"

at "$p" start plugin-release change=abc; r=$(runid)
at "$p" record "$r" plugins answer crew
finish "$r.each-1"; at "$p" record "$r.each-1" sign-off approve --by user
at "$p" next "$r"
check "R13 an approval waits for its approver" "yes" "$(has 'ready approve (approval L0, by user)' "$out")"
at "$p" record "$r" approve approve maybe
check "R13 an outcome outside the options is refused" "1" "$rc"
at "$p" record "$r" approve approve redo --by user
at "$p" next "$r"
check "R13 the outcome drives when: commit skipped, push next" "no|yes" "$(has 'ready commit' "$out")|$(has 'ready push' "$out")"

at "$p" runs
check "R12 runs lists every run with its state" "yes|yes" "$(has 'failed' "$out")|$(has 'running' "$out")"
check "R12 one line per run, the child run included" "3" "$(printf '%s\n' "$out" | grep -c 'plugin-release')"

echo "run: on-fail retry and escalate"
p=$(fresh of); mkdir -p "$p/processes"
def "$p/processes" flaky <<'EOF2'
---
process: flaky
version: 1
---
### build
kind: action
level: L4
run: make
on-fail: retry 1

### fix
kind: action
level: L4
needs: [build]
run: make fix
on-fail: escalate

### ok
kind: approval
needs: [fix]
by: user
EOF2
at "$p" start flaky; r=$(runid)
at "$p" record "$r" build fail "flaky net"
at "$p" next "$r"
check "R14 retry 1: the first failure leaves the step ready" "yes|yes" "$(has 'state: running' "$out")|$(has 'ready build' "$out")"
at "$p" record "$r" build fail "again"
at "$p" next "$r"
check "R14 retry 1: the second failure fails the run" "yes" "$(has 'failed: build — again' "$out")"
at "$p" start flaky; r=$(runid)
at "$p" record "$r" build done
at "$p" record "$r" fix fail "needs a decision"
at "$p" next "$r"
check "R15 escalate: the run waits for a human" "yes|yes" "$(has 'state: escalated' "$out")|$(has 'escalated fix' "$out")"
at "$p" record "$r" fix done --by user
at "$p" next "$r"
check "R15 a human resolves it and the run goes on" "yes" "$(has 'ready ok' "$out")"

echo "run: a default that depends on answers"
p=$(fresh dd); mkdir -p "$p/processes"
def "$p/processes" dflt <<'EOF2'
---
process: dflt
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
EOF2
at "$p" start dflt; r=$(runid)
at "$p" record "$r" breaking answer yes
at "$p" next "$r"
check "R17 the default follows the earlier answer" "yes|no" "$(has 'default: major' "$out")|$(has 'if breaking' "$out")"
at "$p" start dflt; r=$(runid)
at "$p" record "$r" breaking answer no
at "$p" next "$r"
check "R17 no condition holds: the fallback" "yes" "$(has 'default: minor' "$out")"

echo "run: map — a child run per item"
p=$(bare mp)
at "$p" start plugin-release change=abc; r=$(runid)
printf '\n### extra\nkind: action\nlevel: L4\nrun: x.sh\n' >> "$p/processes/plugin-release-one.md"
at "$p" record "$r" plugins answer "crew, task"
at "$p" next "$r"
check "R18 the map starts one child run per item" "yes|yes|yes" "$(has "running each" "$out")|$(has "$r.each-1" "$out")|$(has "$r.each-2" "$out")"
c1="$p/.process-lifecycle/runs/$r.each-1"
check "R18 a child gets the item and the parent's input by name" "yes|yes" "$(has '| plugin | input | crew |' "$(cat "$c1/run.md")")|$(has '| change | input | abc |' "$(cat "$c1/run.md")")"
check "R18 the child names its parent" "yes" "$(has "parent: $r" "$(cat "$c1/run.md")")"
at "$p" next "$r.each-1"
check "R19 a child is pinned to the parent's start" "0|no" "$rc|$(has 'extra' "$out")"
at "$p" record "$r" each done
check "R20 a map with child runs is not recorded by hand" "1|yes" "$rc|$(has 'child runs' "$out")"
finish "$r.each-1"
at "$p" status "$r.each-1"
check "R20 a child run completes on its own" "yes" "$(has 'state: complete' "$out")"
at "$p" next "$r"
check "R20 the map waits for every child" "yes|no" "$(has 'running each' "$out")|$(has 'ready approve' "$out")"
finish "$r.each-2"
at "$p" next "$r"
check "R21 every child complete: the map is done, the approval ready" "yes|yes" "$(has '| each | done |' "$(cat "$p/.process-lifecycle/runs/$r/run.md")")|$(has 'ready approve' "$out")"
check "R21 the approval shows a digest of the children" "yes|yes" "$(has "$r.each-2 (complete)" "$out")|$(has 'bump answer:major' "$out")"

p=$(bare mf)
at "$p" start plugin-release change=abc; r=$(runid)
at "$p" record "$r" plugins answer "crew"
at "$p" record "$r.each-1" tests fail "red"
at "$p" next "$r"
check "R22 a failed child fails the map; on-fail fail ends the parent" "yes|yes" "$(has 'state: failed' "$out")|$(has "failed: each — $r.each-1 failed" "$out")"
at "$p" runs
check "R22 runs lists children too" "yes" "$(has "$r.each-1" "$out")"

echo "run: call"
p=$(fresh cl); mkdir -p "$p/processes"
def "$p/processes" outer <<'EOF2'
---
process: outer
version: 1
inputs: [x]
---
### pick
kind: question
level: L0
options: red | blue

### c
kind: call
needs: [pick]
run: inner

### ok
kind: approval
needs: [c]
by: user
EOF2
def "$p/processes" inner <<'EOF2'
---
process: inner
version: 1
inputs: [x, pick]
---
### draft
kind: action
level: L2
EOF2
at "$p" start outer x=1; r=$(runid)
at "$p" record "$r" pick answer blue
check "R23 a call starts one child with inputs by name" "yes|yes" "$(has '| pick | input | blue |' "$(cat "$p/.process-lifecycle/runs/$r.c/run.md")")|$(has '| x | input | 1 |' "$(cat "$p/.process-lifecycle/runs/$r.c/run.md")")"
at "$p" record "$r.c" draft done "v1 written"
at "$p" next "$r"
check "R23 the child done, the parent's approval is ready with its digest" "yes|yes" "$(has 'ready ok' "$out")|$(has 'draft done' "$out")"

echo "run: waits"
p=$(fresh wt); mkdir -p "$p/processes"
def "$p/processes" hand <<'EOF2'
---
process: hand
version: 1
---
### ask
kind: question
level: L0
from: alice

### past
kind: wait
until: 2000-01-01

### future
kind: wait
until: 2999-01-01 12:00

### probe
kind: wait
check: scripts/ready.sh staging

### mine
kind: question
level: L0

### ok
kind: approval
needs: [ask, past, future, probe, mine]
by: bob
EOF2
at "$p" start hand; r=$(runid)
check "R24 a time already passed: the wait is done by itself" "yes" "$(has '| past | done |' "$(cat "$p/.process-lifecycle/runs/$r/run.md")")"
check "R24 a time still ahead waits" "yes" "$(has 'waiting future (wait until 2999-01-01 12:00 UTC)' "$out")"
check "R24 a check is shown for Claude to run" "yes" "$(has 'check probe (wait) — run scripts/ready.sh staging' "$out")"
check "R24 a question from someone else says who" "yes" "$(has 'ready ask (question L0) — waits for alice' "$out")"
at "$p" waits
check "R25 waits groups by who" "yes|yes|yes|yes" "$(has "alice: $r ask" "$out")|$(has "time: $r future" "$out")|$(has "check: $r probe" "$out")|$(has "user: $r mine" "$out")"
at "$p" waits alice
check "R25 waits <who> filters" "yes|no" "$(has "alice: $r ask" "$out")|$(has "user:" "$out")"
at "$p" record "$r" probe done
at "$p" record "$r" future done --by user
at "$p" record "$r" ask answer yes --by alice
at "$p" record "$r" mine answer no --by user
at "$p" next "$r"
check "R26 an approval by someone else waits for them" "yes" "$(has 'ready ok (approval L0, by bob) — waits for bob' "$out")"
at "$p" waits bob
check "R26 and shows in their waits" "yes" "$(has "bob: $r ok" "$out")"

echo "run: stale"
p=$(fresh stale); mkdir -p "$p/processes"; echo "draft 1" > "$p/spec.md"
def "$p/processes" chain <<'EOF2'
---
process: chain
version: 1
inputs: [spec, mode]
---
### a
kind: question
level: L0
needs: [spec]
options: x | y

### b
kind: action
level: L2
needs: [a]

### c
kind: action
level: L2
needs: [b]

### side
kind: action
level: L4
run: side.sh

### m
kind: question
level: L0
when: mode = fast

### ok
kind: approval
needs: [c, side, m]
by: user
EOF2
at "$p" start chain spec=spec.md mode=fast; r=$(runid); log="$p/.process-lifecycle/runs/$r/run.md"
check "R27 a file input gets its version at start; a plain value does not" "yes|no" "$(has '| spec | version |' "$(cat "$log")")|$(has '| mode | version |' "$(cat "$log")")"
at "$p" redo "$r" b
check "R27 a step with no result has nothing to redo" "1|yes" "$rc|$(has 'nothing to redo' "$out")"
for n in a:answer:x b:done: c:done: side:done: m:answer:yes ok:approve:; do
    IFS=: read -r s e v <<EOF3
$n
EOF3
    at "$p" record "$r" "$s" "$e" $v
done
at "$p" next "$r"
check "R27 the run completes first" "yes" "$(has 'state: complete' "$out")"
at "$p" redo "$r" a "the spec was reviewed"
check "R27 redo logs one reset row" "0|yes" "$rc|$(has '| a | reset | the spec was reviewed |' "$(cat "$log")")"
at "$p" next "$r"
check "R27 the step is ready again and says why" "yes|yes" "$(has 'state: running' "$out")|$(has 'ready a (question L0) — stale: the spec was reviewed' "$out")"
at "$p" status "$r"
check "R27 everything below goes stale, the rest keeps its result" "yes|yes|yes|yes" "$(rowis 'open, stale' b)|$(rowis 'open, stale' ok)|$(rowis done side)|$(rowis answer:yes m)"
at "$p" record "$r" b done
check "R27 a stale step waits for what it needs again" "1|yes" "$rc|$(has 'not ready' "$out")"
at "$p" record "$r" a answer y
at "$p" status "$r"
check "R27 recording it again clears stale" "yes|yes" "$(rowis answer:y a)|$(rowis 'ready, stale' b)"
at "$p" set "$r" mode=slow
check "R28 set logs the new input" "0|yes" "$rc|$(has '| mode | input | slow |' "$(cat "$log")")"
at "$p" status "$r"
check "R28 a step reading the input goes stale and is re-evaluated" "yes" "$(rowis skipped m)"
at "$p" set "$r" nope=1
check "R28 an unknown input is refused" "1|yes" "$rc|$(has 'nope is not an input' "$out")"
at "$p" set "$r" mode=slow
check "R28 the same value changes nothing" "1" "$(grep -c '| mode | input | slow |' "$log")"
for s in b c; do at "$p" record "$r" $s done; done; at "$p" record "$r" ok approve
at "$p" next "$r"
check "R29 complete again" "yes" "$(has 'state: complete' "$out")"
echo "draft 2" > "$p/spec.md"
at "$p" next "$r"
check "R29 a changed file makes its users stale" "yes|yes" "$(has 'ready a (question L0) — stale: spec.md changed' "$out")|$(grep -c '| spec | version |' "$log" | grep -qx 2 && echo yes)"
at "$p" next "$r"
check "R29 an unchanged file adds nothing" "2" "$(grep -c '| spec | version |' "$log")"

echo "run: a stale call starts new child runs"
p=$(fresh gen); mkdir -p "$p/processes"
def "$p/processes" kid <<'EOF2'
---
process: kid
version: 1
---
### x
kind: action
level: L2

### fine
kind: approval
needs: [x]
by: user
EOF2
def "$p/processes" top <<'EOF2'
---
process: top
version: 1
---
### go
kind: call
run: kid

### ok
kind: approval
needs: [go]
by: user
EOF2
at "$p" start top; r=$(runid)
at "$p" record "$r.go" x done; at "$p" record "$r.go" fine approve
at "$p" redo "$r" go "redo the kid"
at "$p" next "$r"
check "R30 a stale call starts a new generation; the old run stays" "yes|yes" "$(has "$r.go.g2 (running)" "$out")|$([ -f "$p/.process-lifecycle/runs/$r.go/run.md" ] && echo yes)"
at "$p" record "$r.go.g2" x done; at "$p" record "$r.go.g2" fine approve
at "$p" next "$r"
check "R30 the new generation finishes the step" "yes" "$(has 'ready ok' "$out")"

echo "run: and binds tighter than or"
p=$(fresh an); mkdir -p "$p/processes"
def "$p/processes" cond <<'EOF2'
---
process: cond
version: 1
---
### a
kind: question
level: L0
options: yes | no

### b
kind: question
level: L0
options: yes | no

### c
kind: action
level: L4
needs: [a, b]
run: x
when: a = no or a = yes and b = yes
EOF2
at "$p" start cond; r=$(runid)
at "$p" record "$r" a answer yes
at "$p" record "$r" b answer no
at "$p" status "$r"
check "R16 no or (yes and no) is false: c skipped" "yes" "$(has 'skipped          c' "$out")"

echo "run: long values in status"
p=$(fresh longval); mkdir -p "$p/processes"
def "$p/processes" talk <<'EOF2'
---
process: talk
version: 1
---
### say
kind: question
level: L0

### word
kind: question
level: L0
needs: [say]

### tag
kind: question
level: L0
needs: [word]
EOF2
at "$p" start talk; r=$(runid)
at "$p" record "$r" say answer "a long answer from team A about the deal"
at "$p" record "$r" word answer "довга відповідь клієнта"
at "$p" record "$r" tag answer "так"
at "$p" status "$r"
check "R31 a long value is cut to the column, the id stays in line" "yes" "$(has ' answer:a long... say ' "$out")"
check "R31 the full value stays in the log" "yes" "$(has 'a long answer from team A about the deal' "$(cat "$p/.process-lifecycle/runs/$r/run.md")")"
w="$(printf '%s\n' "$out" | grep ' word ')"
check "R31 a cut never splits a letter, and the column holds" "0|yes" \
    "$(( $(printf '%s' "$w" | LC_ALL=C tr -cd '\200-\377' | wc -c) % 2 ))|$(printf '%s\n' "$w" | grep -q 'answer:довга \.\.\. word  *question' && echo yes || echo no)"
check "R31 a short value is padded by letters, not bytes" "yes" "$(has ' answer:так       tag ' "$out")"

summary
