#!/usr/bin/env bash
# people.test.sh — working with other people: the request text for a waiting step, and where an answer
# came from (record --via), the exchange folder of request and answer files, and layered contacts.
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

echo "people: exchange folder"
at "$p" start deal client=beta
r=$(runid)
at "$p" request "$r" price --exchange
check "X1 without an exchange folder, --exchange is refused" "1|yes" "$rc|$(has 'exchange' "$out")"
printf '{ "exchange": "shared" }\n' > "$p/.process-lifecycle.json"
at "$p" request "$r" price --exchange
f="$p/shared/$r/price.request.md"
check "X2 request --exchange writes the owner's request file" "0|yes|yes" "$rc|$([ -f "$f" ] && echo yes)|$(has 'Which price list' "$(cat "$f" 2>/dev/null)")"
touch -t 202001010000 "$f"; at "$p" request "$r" price --exchange
m=$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f")
check "X2 an unchanged request is not rewritten" "yes" "$([ "$m" -lt 1600000000 ] && echo yes)"
printf -- '---\nvalue: medium\n---\n' > "$p/shared/$r/price.anna.answer.md"
at "$p" next "$r"
check "X3 an answer that fails validation is reported, not logged" "yes|yes|no" \
    "$(has 'price.anna.answer.md' "$out")|$(has 'not one of' "$out")|$(has 'via exchange' "$(cat "$p/.process-lifecycle/runs/$r/run.md")")"
printf -- '---\nvalue: low\n---\nThanks.\n' > "$p/shared/$r/price.anna.answer.md"
at "$p" next "$r"
log="$(cat "$p/.process-lifecycle/runs/$r/run.md")"
check "X4 next reads a valid answer and logs who and the file" "yes|yes" \
    "$(has "| price | answer | low | anna via exchange $r/price.anna.answer.md |" "$log")|$(has 'ready draft' "$out")"
at "$p" next "$r"
check "X5 a file already in the log is never read again" "1" "$(grep -c 'via exchange' "$p/.process-lifecycle/runs/$r/run.md")"
at "$p" redo "$r" price
at "$p" next "$r"
check "X5 after a redo the old answer file does not come back" "yes|1" \
    "$(has 'ready price' "$out")|$(grep -c 'via exchange' "$p/.process-lifecycle/runs/$r/run.md")"
at "$p" record "$r" price answer high --by anna --via mail
at "$p" record "$r" draft done
printf -- '---\nvalue: accepted\n---\n' > "$p/shared/$r/sign.bob.answer.md"
at "$p" waits
check "X6 waits reads answers too; an approval is logged as approve" "yes|no" \
    "$(has "| sign | approve | accepted | bob via exchange $r/sign.bob.answer.md |" "$(cat "$p/.process-lifecycle/runs/$r/run.md")")|$(has "bob: $r" "$out")"
printf -- '---\nvalue: high\n---\n' > "$p/shared/$r/nope.carl.answer.md"
at "$p" next "$r"
check "X7 an answer for an unknown step is reported" "yes" "$(has 'nope.carl.answer.md' "$out")"

echo "people: ask, the text for a respondent outside the team"
q=$(fresh ask); mkdir -p "$q/processes"
def "$q/processes" offer <<'EOF2'
---
process: offer
version: 1
inputs: [client]
---
### draft
kind: action
level: L2

### gate
kind: approval
needs: [draft]
by: client
options: accepted | changes
ask: Is the offer we sent you right for you, or what should change?
Team: record changes in the inputs file and redo the leftmost affected step.

### budget
kind: question
level: L0
from: client
ask: What budget do you plan for the first stage?
Team: the budget limits the scope.

EOF2
at "$q" start offer client=acme; r=$(runid)
at "$q" request "$r" budget
check "A1 ask: the respondent's question replaces the team's text" "0|yes|no" \
    "$rc|$(has 'What budget do you plan for the first stage?' "$out")|$(has 'Team:' "$out")"
check "A1 and the run's inputs are left out" "no|yes" "$(has 'client=acme' "$out")|$(has 'Answer with your value' "$out")"
at "$q" record "$r" draft done
at "$q" request "$r" gate
check "A2 an approval with ask: has no internal digest, keeps the options" "0|yes|no|no|yes" \
    "$rc|$(has 'Is the offer we sent you right for you' "$out")|$(has 'covers:' "$out")|$(has 'Team:' "$out")|$(has 'Answer with one of: accepted | changes' "$out")"
q=$(fresh askbad); mkdir -p "$q/processes"
def "$q/processes" bad <<'EOF2'
---
process: bad
version: 1
---
### act
kind: action
level: L0
ask: not a question
EOF2
at "$q" lint
check "A3 ask: only on a step that waits for someone" "ERROR ask" "$(codes)"
check "A3 one finding" "1" "$(printf '%s\n' "$out" | grep -c 'ERROR')"

echo "people: contacts"
c=$(fresh contacts); mkdir -p "$c/cfg/process-lifecycle" "$c/lib/team"
printf '### anna\nmail: anna@home.example\n' > "$c/cfg/process-lifecycle/contacts.md"
printf '### anna\nmail: anna@work.example\nchat: anna-k\n\n### bob\nmail: bob@work.example\n' > "$c/contacts.md"
printf '### anna\nphone: 555-0100\nchat: team-anna\n' > "$c/lib/team/contacts.md"
printf '{ "contacts": ["contacts.md", "lib/team/contacts.md"] }\n' > "$c/.process-lifecycle.json"
out="$(cd "$c" && CLAUDE_PROJECT_DIR="$c" CLAUDE_CONFIG_DIR="$c/cfg" bash "$S/process.sh" contact anna 2>&1)"; rc=$?
check "C1 the narrowest layer wins key by key, and says where each came from" "0|yes|yes|yes" \
    "$rc|$(has 'mail: anna@home.example  (user)' "$out")|$(has 'chat: anna-k  (contacts.md)' "$out")|$(has 'phone: 555-0100  (lib/team/contacts.md)' "$out")"
check "C1 a wider layer never overrides" "no|no" "$(has 'anna@work.example' "$out")|$(has 'team-anna' "$out")"
out="$(cd "$c" && CLAUDE_PROJECT_DIR="$c" CLAUDE_CONFIG_DIR="$c/cfg" bash "$S/process.sh" contact carl 2>&1)"; rc=$?
check "C2 nobody recorded: exit 1, and the L0 fallback is named" "1|yes" "$rc|$(has 'ask the user' "$out")"
out="$(cd "$c" && CLAUDE_PROJECT_DIR="$c" CLAUDE_CONFIG_DIR="$c/none" bash "$S/process.sh" contact bob 2>&1)"; rc=$?
check "C3 no user layer: the project's layers alone" "0|yes" "$rc|$(has 'mail: bob@work.example  (contacts.md)' "$out")"
out="$(cd "$c" && env -u CLAUDE_CONFIG_DIR HOME="$c/nohome" CLAUDE_PROJECT_DIR="$c" bash "$S/process.sh" contact bob 2>&1)"; rc=$?
check "C3 and with HOME missing" "0|yes" "$rc|$(has 'bob@work.example' "$out")"
printf '{ "contacts": ["gone.md"] }\n' > "$c/.process-lifecycle.json"
out="$(cd "$c" && CLAUDE_PROJECT_DIR="$c" CLAUDE_CONFIG_DIR="$c/cfg" bash "$S/process.sh" contact anna 2>&1)"; rc=$?
check "C4 a missing layer is noted, the rest still read" "0|yes|yes" "$rc|$(has 'gone.md' "$out")|$(has 'anna@home.example' "$out")"
out="$(cd "$c" && CLAUDE_PROJECT_DIR="$c" CLAUDE_CONFIG_DIR="$c/cfg" bash "$S/process.sh" contact 2>&1)"; rc=$?
check "C5 contact with no name lists everyone recorded" "0|yes" "$rc|$(has 'anna' "$out")"

summary
