#!/usr/bin/env bash
# ladder.test.sh — the ladder report: candidates to move up or down the automation ladder, read from the
# project's runs, with the evidence; thresholds from .process-lifecycle.json.
. "$(dirname "$0")/helpers.sh"

at() { local p="$1"; shift; out="$(cd "$p" && CLAUDE_PROJECT_DIR="$p" bash "$S/process.sh" "$@" 2>&1)"; rc=$?; }
runid() { printf '%s\n' "$out" | sed -n 's/^run: //p' | head -1; }

p=$(fresh ladder); mkdir -p "$p/processes"
def "$p/processes" rel <<'EOF'
---
process: rel
version: 1
---
### ask
kind: question
level: L0
options: a | b

### draft
kind: action
level: L2
needs: [ask]

### shaky
kind: action
level: L4
run: s.sh
on-fail: retry 3

### ok
kind: approval
needs: [draft, shaky]
options: accepted | changes
by: user
EOF

# one <shaky fails first: yes|no> <approval outcome> [answer] — one run of rel, driven to the end.
one() {
    local r
    at "$p" start rel; r=$(runid)
    at "$p" record "$r" ask answer "${3:-a}" --by user
    at "$p" record "$r" draft done
    [ "$1" = yes ] && at "$p" record "$r" shaky fail "flaky"
    at "$p" record "$r" shaky done
    at "$p" record "$r" ok approve "$2" --by user
    sleep 1   # run ids carry the second: keep them apart and in order
}

echo "ladder: nothing yet"
at "$p" ladder
check "D1 no runs: says so, exit 0" "0|yes" "$rc|$(has 'no finished steps' "$out")"

echo "ladder: candidates"
one yes accepted; one yes accepted; one no accepted; one no accepted; one no accepted
at "$p" ladder
check "D2 the report says what it read and the thresholds" "yes|yes" "$(has 'ladder: 5 runs read' "$out")|$(has 'up after 5 clean runs in a row' "$out")"
check "D2 an AI step clean in the last 5 runs moves up" "yes" "$(has 'up: rel draft L2 -> L3 — clean in the last 5 runs' "$out")"
check "D2 a script that failed in 2 of 5 runs moves down" "yes" "$(has 'down: rel shaky L4 -> L3 — reworked in 2 of 5 runs (40%)' "$out")"
check "D2 a question always answered alike is named" "yes" "$(has 'same: rel ask L0 — answered a in the last 5 runs' "$out")"
check "D2 an approval is never a candidate" "no" "$(has 'rel ok' "$out")"

echo "ladder: evidence breaks"
one no changes
at "$p" ladder
check "D3 an approval asking for changes counts as rework for what it covers" "no|yes" "$(has 'up: rel draft' "$out")|$(has 'ladder: 6 runs read' "$out")"

echo "ladder: config"
printf '{ "ladderUp": "8", "ladderDown": "60", "ladderMin": "3" }\n' > "$p/.process-lifecycle.json"
at "$p" ladder
check "D4 thresholds come from the config (shaky: 3 of 6 = 50% < 60)" "yes|no|no" "$(has 'up after 8 clean runs in a row, down at 60% rework' "$out")|$(has 'same: rel ask' "$out")|$(has 'down: rel shaky' "$out")"
printf '{ "ladderUp": 8 }\n' > "$p/.process-lifecycle.json"
at "$p" ladder
check "D4 a number may be written bare" "yes" "$(has 'up after 8 clean' "$out")"
printf '{ "ladderUp": "lots" }\n' > "$p/.process-lifecycle.json"
at "$p" ladder
check "D4 a bad threshold is refused" "1|yes" "$rc|$(has 'ladderUp' "$out")"
rm -f "$p/.process-lifecycle.json"

echo "ladder: a filter and a moved step"
at "$p" ladder nope
check "D5 a process with no runs" "yes" "$(has 'no finished steps' "$out")"
awk '{ if ($0 == "level: L2" || $0 == "level: L4") $0 = "level: L3"; if ($0 != "run: s.sh") print }' "$p/processes/rel.md" > "$p/rel.tmp" && mv "$p/rel.tmp" "$p/processes/rel.md"
one no accepted
at "$p" ladder rel
check "D5 evidence counts only runs at the step's current level" "no|no|yes" "$(has 'up: rel draft' "$out")|$(has 'down: rel shaky' "$out")|$(has 'ladder: 7 runs read' "$out")"

echo "ladder: a different answer"
at "$p" ladder rel
check "D6 before: the same answer in the last 5 runs" "yes" "$(has 'same: rel ask L0 — answered a' "$out")"
one no accepted b
at "$p" ladder rel
check "D6 one different answer ends it" "no" "$(has 'same: rel ask' "$out")"

summary
