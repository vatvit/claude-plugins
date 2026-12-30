#!/usr/bin/env bash
# Tests for docs.sh verify / tiers (PLUG-214): who confirmed a doc's current text, the tier derived from it, and
# where it is shown (advice, find). Criterion numbers are the task's.
#
#   bash docs-manager/scripts/test/verify.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 bash docs-manager/scripts/test/verify.test.sh
set -uo pipefail
. "$(dirname "$0")/lib.sh"

run() { bash "$DOCS" "$@" 2>&1; }
tier() { run tiers "$(dirname "$1")" | awk -v p="$1 — " 'index($0, p) == 1 { print substr($0, length(p) + 1) }'; }   # tier <doc>
word() { tier "$1" | sed 's/ (.*//'; }
at_of() { sed -n 's/.*at: \([0-9TZ:-]*\).*/\1/p' "$1" | tail -1; }
body='# Rules\n\nWe pay in euro.\n'

echo "== no fields, and generated alone (1, 2) =="
R=$(fresh v1); card "$R" "The root of the docs set"; printf "$body" | doc "$R/a.md" "The rules for paying people"
run index --write "$R" >/dev/null
check "V1a check is as before" "docs check: OK" "$(run check "$R")"
check "V1b advice says nothing" "" "$(run advice "$R")"
check "V1c a doc with neither field is unverified" "unverified" "$(tier "$R/a.md")"
check "V1d find shows no tier" "no" "$(has "$(run find euro --in "$R")" "[")"
printf "$body" | doc "$R/a.md" "The rules for paying people" "generated: { by: agent:claude, at: 2026-01-02T10:00:00Z }"
check "V2a generated only: unverified" "unverified" "$(tier "$R/a.md")"
check "V2b check is still OK" "docs check: OK" "$(run check "$R")"
check "V2c find shows it" "yes" "$(has "$(run find euro --in "$R")" "The rules for paying people [unverified]")"

echo "== recording (3, 6, 7) =="
before=$(cat "$R/a.md"); out=$(run verify "$R/a.md"); rc=$?
check "V6a no actor: refused, says so" "2 yes" "$rc $(has "$out" "say who confirmed it")"
check "V6b the file is untouched" "$before" "$(cat "$R/a.md")"
for bad in "human:" "a, b" "x }" "a: b" "x #y" "'q'"; do
  run verify "$R/a.md" --by "$bad" >/dev/null; rc=$?; check "V6c not an actor id: $bad" "2" "$rc"
done
check "V6d still untouched" "$before" "$(cat "$R/a.md")"
run verify "$R/a.md" --by ci-check >/dev/null
check "V3a another actor only: machine-confirmed" "machine-confirmed" "$(word "$R/a.md")"
run verify "$R/a.md" --by human:jane >/dev/null
check "V3b a person: human-reviewed" "human-reviewed" "$(word "$R/a.md")"
check "V3c names them and the day" "yes" "$(has "$(tier "$R/a.md")" "(human:jane, $(at_of "$R/a.md" | cut -c1-10))")"
check "V3d find shows it" "yes" "$(has "$(run find euro --in "$R")" "[human-reviewed (human:jane, ")"
out=$(run verify "$R/a.md" --by human:jane)
check "V7a the same again writes nothing" "yes 1" "$(has "$out" "ALREADY VERIFIED") $(grep -c 'human:jane' "$R/a.md")"
check "V7b only the verified field was added" "$before" "$(grep -v -e '^verified:' -e '^  - { by: .*digest: ' "$R/a.md")"
printf -- '---\ntitle: t\n# note\nverified:   # who\n    - by: human:old\n      at: 2020-01-01\n\ntags: [a, b]\n---\nno newline at the end' > "$R/b.md"
chmod 640 "$R/b.md"; run verify "$R/b.md" --by human:jane >/dev/null
check "V7c into an existing list, its indent and the rest kept" \
  "$(printf -- '---\ntitle: t\n# note\nverified:   # who\n    - by: human:old\n      at: 2020-01-01\n\n    - { EV }\ntags: [a, b]\n---\nno newline at the end|')" \
  "$(sed 's/{ by: human:jane.*}/{ EV }/' "$R/b.md"; [ -z "$(tail -c 1 "$R/b.md" | tr -d 'd')" ] && printf '|')"
check "V7d the mode is kept" "-rw-r-----" "$(ls -l "$R/b.md" | cut -c1-10)"
for form in '[]' '[{ by: ci, at: 2020-01-01 }]' '{ by: ci, at: 2020-01-01 }'; do
  printf "$body" | doc "$R/c.md" "A flow form" "verified: $form"
  run verify "$R/c.md" --by human:jane >/dev/null
  check "V7e added to the flow form $form" "human-reviewed" "$(word "$R/c.md")"
done
printf "$body" | doc "$R/c.md" "A block map" "verified:" "  by: ci" "  at: 2020-01-01"; before=$(cat "$R/c.md")
run verify "$R/c.md" --by human:jane >/dev/null; rc=$?
check "V7f a form it cannot extend: refused, untouched" "1 yes" "$rc $([ "$before" = "$(cat "$R/c.md")" ] && echo yes || echo no)"
printf 'plain\n' > "$R/n.md"; printf "$body" | doc "$R/d.md"; before=$(cat "$R/d.md")
run verify "$R/d.md" "$R/n.md" --by ci >/dev/null; rc=$?
check "V7g one bad doc: none is written" "1 yes" "$rc $([ "$before" = "$(cat "$R/d.md")" ] && echo yes || echo no)"
rm "$R/n.md"
printf "$body" | doc "$R/x.gdrive.md"; run verify "$R/x.gdrive.md" --by ci >/dev/null; rc=$?
check "V7h a card is refused" "1" "$rc"

echo "== the text changes (4) =="
R=$(fresh v4); card "$R" "The root of the docs set"; printf "$body" | doc "$R/a.md" "The rules for paying people"
run verify "$R/a.md" --by human:jane >/dev/null; day=$(at_of "$R/a.md" | cut -c1-10)
sed 's/euro/dollars/' "$R/a.md" > "$R/a.tmp"; mv "$R/a.tmp" "$R/a.md"
check "V4a unverified, naming the old confirmation" "unverified (confirmed by human:jane on $day, changed since)" "$(tier "$R/a.md")"
check "V4b the event stays in the file" "1" "$(grep -c 'human:jane' "$R/a.md")"
check "V4c advice reports it, in any folder" "yes" "$(has "$(run advice "$R")" "ADVICE verify: $R/a.md: confirmed by human:jane on $day, changed since")"
run index --write "$R" >/dev/null; out=$(run check "$R"); rc=$?
check "V4d check only counts it" "0 yes" "$rc $(has "$out" "advice: 1 findings")"
run verify "$R/a.md" --by ci >/dev/null
check "V4e a tool's check does not hide the lapsed person's" "yes" "$(has "$(tier "$R/a.md")" "confirmed by human:jane on $day, changed since")"
run verify "$R/a.md" --by human:jane >/dev/null
check "V4f confirmed again: both events kept, nothing lapsed" "2 no" "$(grep -c 'human:jane' "$R/a.md") $(has "$(tier "$R/a.md")" "changed since")"

echo "== mechanical edits (5) =="
P=$(fresh v5); mkdir -p "$P/docs/ops"; R=docs
( cd "$P" || exit 1
  card docs "The root of the docs set"; card docs/ops "How the thing is run"
  printf '# B\n' | doc docs/b.md "The other doc of the set"
  printf -- '---\ntitle: d\n---\n\n```mermaid\nflowchart LR\n  a --> b\n```\n' > docs/ops/flow.diagram.md
  printf '# A\n\nSee [b](../b.md#b), [b](<../b.md> "B") and [site](https://x.example/a).\n\n<!-- DIAGRAM:flow.diagram.md -->\n\n[ref]: ../b.md\n' | doc docs/ops/a.md "The doc a person confirmed"
  run verify docs/ops/a.md docs/ops/_index.md --by human:jane >/dev/null )
in_p() { ( cd "$P" && "$@" ); }
in_p run index --write docs >/dev/null; in_p run diagram index --write docs >/dev/null
check "V5a index and diagram blocks were written" "1 1" "$(grep -c 'AUTO-INDEX:START' "$P/docs/ops/_index.md") $(grep -c 'AUTO-DIAGRAM:START' "$P/docs/ops/a.md")"
check "V5b the docs stay confirmed" "human-reviewed human-reviewed" "$(in_p word docs/ops/a.md) $(in_p word docs/ops/_index.md)"
in_p run move docs/b.md docs/ref/b2.md >/dev/null
check "V5c a link re-pointed by move" "yes human-reviewed" "$(has "$(cat "$P/docs/ops/a.md")" "../ref/b2.md#b") $(in_p word docs/ops/a.md)"
in_p run move docs/ops/a.md docs/ref/deep/a.md >/dev/null
check "V5d the doc itself moved" "human-reviewed" "$(in_p word docs/ref/deep/a.md)"
A="$P/docs/ref/deep/a.md"; cp "$A" "$TMP/keep"
sed 's|x.example/a|x.example/other|' "$TMP/keep" > "$A"; check "V5e another URL is a change" "unverified" "$(in_p word docs/ref/deep/a.md)"
sed 's|\[site\]|[page]|' "$TMP/keep" > "$A"; check "V5f another link text is a change" "unverified" "$(in_p word docs/ref/deep/a.md)"
{ cat "$TMP/keep"; printf '\n```\n<!-- AUTO-INDEX:START -->\nan example\n<!-- AUTO-INDEX:END -->\n```\n'; } > "$A"; in_p run verify docs/ref/deep/a.md --by human:jane >/dev/null
sed 's/an example/another/' "$A" > "$TMP/t"; cat "$TMP/t" > "$A"; check "V5g a block shown in a code fence is text" "unverified" "$(in_p word docs/ref/deep/a.md)"

{ cat "$TMP/keep"; printf '\n<!-- AUTO-INDEX:START -->\nnever closed\n'; } > "$A"; in_p run verify docs/ref/deep/a.md --by human:jane >/dev/null
printf 'A new rule.\n' >> "$A"; check "V5h a block never closed hides nothing" "unverified" "$(in_p word docs/ref/deep/a.md)"

echo "== events another tool wrote (8, dates) =="
R=$(fresh v8); card "$R" "The root of the docs set"
ev() { local g="$1"; shift; printf "$body" | doc "$R/a.md" "The rules for paying people" ${g:+"generated: $g"} "verified:" "$@"; word "$R/a.md"; }
G='{ by: agent:claude, at: 2026-01-02T10:00:00Z }'
check "V8a no by: ignored" "unverified" "$(ev "$G" '  - { at: 2026-02-01 }')"
check "V8b no at: ignored" "unverified" "$(ev "$G" '  - { by: human:jane }')"
for bad in yesterday 2026-13-01 2026-02-01T25:00Z 01.02.2026; do
  check "V8c unreadable date: $bad" "unverified" "$(ev "$G" "  - { by: human:jane, at: $bad }")"
done
check "V8d no digest, after generated.at: current" "human-reviewed" "$(ev "$G" '  - { by: human:jane, at: 2026-01-02T10:00:01Z }')"
check "V8e older than generated.at: history" "unverified" "$(ev "$G" '  - { by: human:jane, at: 2026-01-02T09:59:59Z }')"
check "V8f compared as times, not text" "unverified" "$(ev "$G" '  - { by: human:jane, at: 2026-01-02T11:30:00+02:00 }')"
check "V8g block-style events" "human-reviewed" "$(ev "$G" '  - by: ci' '    at: 2026-01-03' '  - by: "human:jane"' '    at: "2026-01-04"')"
check "V8h an unreadable generated.at: dates prove nothing" "unverified" "$(ev '{ by: x, at: soon }' '  - { by: human:jane, at: 2026-02-01 }')"
printf "$body" | doc "$R/a.md" "d" "generated:" "  by: agent:claude" "  at: 2026-01-02" "verified: [{ by: ci, at: 2026-01-01 }, { by: human:jane, at: 2026-01-03 }]"
check "V8i a block map and a flow list" "human-reviewed" "$(word "$R/a.md")"
run verify "$R/a.md" --by human:jane >/dev/null
sed 's/  at: 2026-01-02/  at: 2099-01-01/' "$R/a.md" > "$R/t"; mv "$R/t" "$R/a.md"
check "V8j generated.at later than a confirmation voids it, digest or not" "unverified" "$(word "$R/a.md")"
run verify "$R/a.md" --by human:joe >/dev/null; rc=$?
check "V8k a generated.at in the future: refused" "1 0" "$rc $(grep -c joe "$R/a.md")"

echo "== docs a person is asked for =="
R=$(fresh v9); card "$R" "The root of the docs set"; card "$R/dec" "Decisions the project has made" "advice-verify: human"
printf "$body" | doc "$R/a.md" "Notes that nobody has to confirm"; printf "$body" | doc "$R/dec/b.md" "The decision on paying people"
printf "$body" | doc "$R/dec/c.md" "A draft that nobody has to read" "advice-verify: off"
printf "$body" | doc "$R/r.md" "One required doc in a free folder" "advice-verify: human"
out=$(run advice "$R")
check "V9a only the marked docs" "$(printf '%s\n%s' "$R/dec/b.md" "$R/r.md")" "$(echo "$out" | sed -n 's/^ADVICE verify: \(.*\): no person.*/\1/p')"
run verify "$R/dec/b.md" "$R/r.md" --by human:jane >/dev/null
check "V9b confirmed: nothing left to say" "" "$(run advice "$R")"
card "$R/dec" "Decisions the project has made" "advice-verify: yes"
check "V9c a bad value is reported" "yes" "$(has "$(run advice "$R")" "ADVICE SETTING: $R/dec/_index.md: advice-verify: yes")"
sum=$(tree_sum "$R"); run tiers "$R" >/dev/null; run advice "$R" >/dev/null; run find euro --in "$R" >/dev/null; run check "$R" >/dev/null
check "V9d nothing but verify writes" "$sum" "$(tree_sum "$R")"
check "V9e the totals" "tiers: 4 docs: 2 human-reviewed, 0 machine-confirmed, 2 unverified; 0 changed since a confirmation" "$(run tiers "$R" | tail -1)"

report verify
