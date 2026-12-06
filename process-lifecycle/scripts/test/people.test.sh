#!/usr/bin/env bash
# people.test.sh — working with other people: the request text for a waiting step, and where an answer
# came from (record --via).
. "$(dirname "$0")/helpers.sh"

at() { local p="$1"; shift; out="$(cd "$p" && CLAUDE_PROJECT_DIR="$p" bash "$S/process.sh" "$@" 2>&1)"; rc=$?; }
runid() { printf '%s\n' "$out" | sed -n 's/^run: //p' | head -1; }

p=$(fresh people); mkdir -p "$p/processes"
def "$p/processes" deal <<'EOF'
---
process: deal
version: 3
inputs: [client]
---
### price
kind: question
level: L0
from: anna
options: low | high
default: high
> Which price list does the client get?

### draft
kind: action
level: L2
needs: [price]

### sign
kind: approval
needs: [draft]
by: bob
EOF

echo "people: request"
at "$p" start deal client=acme
r=$(runid)
at "$p" request "$r" price
check "Q1 the request names the process, run and step" "0|yes|yes|yes" \
    "$rc|$(has 'deal 3' "$out")|$(has "$r" "$out")|$(has 'price' "$out")"
check "Q1 it carries the question's text, options and default" "yes|yes|yes" \
    "$(has 'Which price list does the client get?' "$out")|$(has 'low | high' "$out")|$(has 'high' "$out")"
check "Q1 it says who it is for and how to answer" "yes|yes" "$(has 'For: anna' "$out")|$(has 'Answer with one of' "$out")"
check "Q1 the inputs give the context" "yes" "$(has 'client=acme' "$out")"
at "$p" request "$r" sign
check "Q2 a step that is not ready has no request" "1|yes" "$rc|$(has 'not ready' "$out")"
at "$p" request "$r" nope
check "Q2 an unknown step is refused" "1|yes" "$(echo "$rc")|$(has 'no node nope' "$out")"

echo "people: record --via"
at "$p" record "$r" price answer low --by anna --via "mail 2026-12-06"
check "V1 an answer is logged with who and where from" "0|yes" "$rc|$(has '| anna via mail 2026-12-06 |' "$(cat "$p/.process-lifecycle/runs/$r/run.md")")"
at "$p" request "$r" draft
check "Q4 an action is the session's own work: no request" "1|yes" "$rc|$(has 'only a question or an approval' "$out")"
at "$p" record "$r" draft done
at "$p" request "$r" sign
check "Q3 an approval's request says what it covers" "0|yes|yes" "$rc|$(has 'covers: draft done' "$out")|$(has 'For: bob' "$out")"
at "$p" record "$r" sign approve --via "chat"
check "V2 --via alone is logged as the source" "0|yes" "$rc|$(has '| via chat |' "$(cat "$p/.process-lifecycle/runs/$r/run.md")")"
at "$p" record "$r" sign approve --via "a|b"
check "V3 a source cannot break the log table" "1|yes" "$rc|$(has 'cannot contain |' "$out")"
at "$p" status "$r"
check "V4 the run reads on as before" "yes" "$(has 'state: complete' "$out")"

summary
