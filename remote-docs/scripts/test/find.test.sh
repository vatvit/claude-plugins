#!/usr/bin/env bash
# Tests for PLUG-183: checking attachments against their provider (due, checked, REMOTE CHANGED) and
# searching local copies (find). No test talks to a provider: listings are fixtures, as Claude writes them.
#
# Dual-target — run on the host (bash 3.2 + BSD) and in a container:
#
#   bash remote-docs/scripts/test/find.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 bash remote-docs/scripts/test/find.test.sh
set -uo pipefail

RD="$(cd "$(dirname "$0")/.." && pwd)/remote.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0 skipped=0

check() { # check <name> <expected> <actual>
    if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "  ok   $1"
    else fail=$((fail+1)); echo "  FAIL $1"; echo "         expected: [$2]"; echo "         actual:   [$3]"; fi
}
has() { echo "$1" | grep -qF -- "$2" && echo yes || echo no; }   # has <haystack> <needle>
fresh() { rm -rf "$TMP/$1"; mkdir -p "$TMP/$1"; echo "$TMP/$1"; }

T1=2026-11-10T10:00:00.000Z; T2=2026-11-12T10:00:00.000Z; T3=2026-11-14T10:00:00.000Z
NOW=1800000000
FOLDER="application/vnd.google-apps.folder"

# setup <name> [extra .source.md lines] — <project>/docs/external/acme, a Drive folder F1 with two cards:
# a.gdrive.md (stamped T1, a local copy written from T1) and b.gdrive.md (stamped T2). Prints the project.
setup() {
    local P A; P=$(fresh "$1"); A="$P/docs/external/acme"; mkdir -p "$A"
    { printf -- '---\nprovider: gdrive\nremote-id: F1\npurpose: reference\nprocessed: local\ncopy-publish: commit\n'
      [ -z "${2:-}" ] || printf '%s\n' "$2"; printf -- '---\n'; } > "$A/.source.md"
    card "$A/a.gdrive.md" FA "$T1" "Retry rules of the vendor API" "$T1"
    card "$A/b.gdrive.md" FB "$T2" "Price list of the vendor"
    printf '# Spec\n\nintro\n\n## Retry\nThe client retries three times.\n\n## Prices\nnone here\n' > "$A/a.gdrive.local.md"
    echo "$P"
}
card() { # card <path> <id> <remote-modified> <description> [copy-modified]
    { printf -- '---\ntitle: t\ndescription: %s\nremote-id: %s\nremote-type: application/pdf\nremote-modified: %s\n' "$4" "$2" "$3"
      [ -z "${5:-}" ] || printf 'copy-modified: %s\n' "$5"
      printf -- '---\n\nThe word quokka is only in this card.\n'; } > "$1"
}
listing() { local r; for r in "$@"; do printf '%s\n' "$r" | tr '|' '\t'; done; }
rd() { RD_NOW="$NOW" bash "$RD" "$@" 2>&1; }

echo "== due (D1–D5) =="

P=$(setup d1); A="$P/docs/external/acme"
out=$(rd due "$P/docs")
check "D1a never checked: due" "yes" "$(has "$out" "$(printf 'due\t%s\tnever\tquery: ' "$A")")"
check "D1b one query: folder, no sub-folders, newer than the oldest stamp" "yes" \
  "$(has "$out" "query: 'F1' in ancestors and mimeType != '$FOLDER' and modifiedTime > '$T1'")"
P=$(setup d2 "recursive: false")
check "D2 not recursive: parentId" "yes" "$(has "$(rd due "$P/docs")" "query: parentId = 'F1' and")"

P=$(setup d3); A="$P/docs/external/acme"; listing > "$P/empty.tsv"
rd checked "$A" "$P/empty.tsv" "$P/docs" >/dev/null
check "D3a just checked: not due" "" "$(RD_NOW=$((NOW + 3599)) bash "$RD" due "$P/docs")"
check "D3b an hour later: due again (default 1h)" "yes" \
  "$(has "$(RD_NOW=$((NOW + 3601)) bash "$RD" due "$P/docs")" "$(printf 'due\t%s\t' "$A")")"
check "D3c the last check is named" "no" "$(has "$(RD_NOW=$((NOW + 3601)) bash "$RD" due "$P/docs")" "never")"

P=$(setup d4 "check-every: 7d"); A="$P/docs/external/acme"; listing > "$P/empty.tsv"
rd checked "$A" "$P/empty.tsv" "$P/docs" >/dev/null
check "D4a check-every 7d: not due after a day" "" "$(RD_NOW=$((NOW + 86400)) bash "$RD" due "$P/docs")"
printf -- '---\ncheck-every: 0\n---\n' > "$P/docs/.source.md"
awk '!/^check-every/' "$A/.source.md" > "$P/t" && mv "$P/t" "$A/.source.md"
check "D4b inherited from the root's .source.md; 0 = always" "yes" \
  "$(has "$(rd due "$P/docs")" "$(printf 'due\t%s\t' "$A")")"
printf -- '---\ncheck-every: soon\n---\n' > "$P/docs/.source.md"
check "D4c bad value: BAD SETTING" "yes" "$(has "$(rd check "$P/docs")" "BAD SETTING: $P/docs/.source.md check-every=soon")"

P=$(fresh d5); mkdir -p "$P/docs/one" "$P/docs/art"
printf -- '---\nprovider: gdrive\npurpose: reference\n---\n' > "$P/docs/one/.source.md"
card "$P/docs/one/x.gdrive.md" FX "$T1" "One file"; card "$P/docs/one/y.gdrive.md" FY "$T1" "Another file"
printf -- '---\nprovider: artifact\npurpose: reference\n---\n' > "$P/docs/art/.source.md"
out=$(rd due "$P/docs")
check "D5a files attached one by one: a metadata read each" "yes" "$(has "$out" "$(printf '%s/docs/one\tnever\tmetadata: 2 cards' "$P")")"
check "D5b artifacts: one listing" "yes" "$(has "$out" "$(printf '%s/docs/art\tnever\tlist: artifacts' "$P")")"

echo "== checked, REMOTE CHANGED (C1–C6) =="

P=$(setup c1); A="$P/docs/external/acme"
before=$(cat "$A/a.gdrive.md" "$A/b.gdrive.md")
listing "FA|a.pdf|application/pdf|$T3" > "$P/l.tsv"
out=$(rd checked "$A" "$P/l.tsv" "$P/docs"); rc=$?
check "C1a changed printed" "0:yes" "$rc:$(has "$out" "$(printf 'changed\tFA\t%s/a.gdrive.md\t%s' "$A" "$T3")")"
check "C1b a filtered listing never gives gone" "no" "$(has "$out" gone)"
check "C1c no card touched" "same" "$([ "$before" = "$(cat "$A/a.gdrive.md" "$A/b.gdrive.md")" ] && echo same || echo changed)"
out=$(rd check "$P/docs")
check "C1d check: REMOTE CHANGED for the card behind" "yes" "$(has "$out" "REMOTE CHANGED: $A/a.gdrive.md (the provider has $T3, the card $T1")"
check "C1e not for the card in step" "no" "$(has "$out" "REMOTE CHANGED: $A/b.gdrive.md")"
check "C1f state outside the docs, no HOME" "yes" "$([ -f "$P/.remote-docs/checks.tsv" ] && echo yes || echo no)"
rd stamp "$A/a.gdrive.md" "$T3" >/dev/null
check "C2 stamped from the seen version: no REMOTE CHANGED" "no" "$(has "$(rd check "$P/docs")" "REMOTE CHANGED")"
P=$(setup c3); A="$P/docs/external/acme"
listing "FA|a.pdf|application/pdf|$T3" > "$P/l.tsv"; rd checked "$A" "$P/l.tsv" "$P/docs" >/dev/null
listing > "$P/e.tsv"; rd checked "$A" "$P/e.tsv" "$P/docs" >/dev/null
check "C3 a later check without the row drops the seen version" "no" "$(has "$(rd check "$P/docs")" "REMOTE CHANGED")"
P=$(setup c4); A="$P/docs/external/acme"
printf 'FA\tonly-three\tfields\n' > "$P/bad.tsv"
out=$(rd checked "$A" "$P/bad.tsv" "$P/docs"); rc=$?
check "C4 bad listing: refused, nothing recorded" "1:yes:no" \
  "$rc:$(has "$out" "Bad listing, line 1"):$([ -f "$P/.remote-docs/checks.tsv" ] && echo yes || echo no)"
check "C5 usage" "2" "$(bash "$RD" checked >/dev/null 2>&1; echo $?)"
if command -v git >/dev/null 2>&1; then
  P=$(setup c6); A="$P/docs/external/acme"
  git -C "$P" init -q && git -C "$P" add -A && git -C "$P" -c user.email=t@t -c user.name=t commit -qm init
  listing "FA|a.pdf|application/pdf|$T3" > "$P/../c6.tsv"; rd checked "$A" "$P/../c6.tsv" "$P/docs" >/dev/null
  check "C6 in git: state under .git, the work tree untouched" "yes:" \
    "$([ -f "$P/.git/remote-docs/checks.tsv" ] && echo yes || echo no):$(git -C "$P" status --porcelain)"
else
  skipped=$((skipped+1)); echo "  skip C6 (no git)"
fi

echo "== find (F1–F7) =="

P=$(setup f1); A="$P/docs/external/acme"
out=$(rd find retry --in "$P/docs"); rc=$?
check "F1a a hit in a copy, under its card's description" "0:yes" \
  "$rc:$(has "$out" "$A/a.gdrive.local.md — Retry rules of the vendor API (copy as of $T1")"
check "F1b the section to read" "yes" "$(has "$out" "  ## Retry (5–7) · 1 hits · 5: ## Retry")"
check "F1c never checked: said" "yes" "$(has "$out" "; due: never checked)")"
check "F1d in step: no STALE" "no" "$(has "$out" STALE)"
rd stamp "$A/a.gdrive.md" "$T2" >/dev/null
check "F2a card newer than the copy: STALE" "yes" "$(has "$(rd find retry --in "$P/docs")" "; STALE: the card is from $T2")"
P=$(setup f2b); A="$P/docs/external/acme"
listing "FA|a.pdf|application/pdf|$T3" > "$P/l.tsv"; rd checked "$A" "$P/l.tsv" "$P/docs" >/dev/null
out=$(rd find retry --in "$P/docs")
check "F2b the provider seen newer: STALE" "yes" "$(has "$out" "; STALE: the provider has $T3")"
check "F3 checked just now: no due mark" "no" "$(has "$out" "due:")"
out=$(rd find quokka --in "$P/docs"); rc=$?
check "F4 cards are not searched here (docs.sh find does)" "1:yes" "$rc:$(has "$out" "nothing in local copies under $P/docs/ for: quokka")"

out=$(rd find 'retry|повтор' "o'k" 're.ry' --in "$P/docs")
check "F5a provider query: alternatives as or, quote escaped" "yes" \
  "$(has "$out" "$A: 'F1' in ancestors and mimeType != '$FOLDER' and (fullText contains 'retry' or fullText contains 'повтор') and fullText contains 'o\\'k'")"
check "F5b a regex term is left out and named" "yes" "$(has "$out" "left out of the provider query: re.ry")"
check "F5c queries printed when nothing local" "yes" "$(has "$(rd find quokka --in "$P/docs")" "$A: 'F1' in ancestors")"
check "F6a bad term: exit 2" "2" "$(rd find 'a(' --in "$P/docs" >/dev/null; echo $?)"
check "F6b missing folder: exit 2" "2" "$(rd find x --in "$P/nope" >/dev/null; echo $?)"

# F7 — the output format is a contract with docs-manager's `docs.sh find` (its find.test.sh pins the same
# three patterns): one search of all docs reads both outputs the same way.
out=$(rd find retry --in "$P/docs")
check "F7a header" "1" "$(echo "$out" | grep -cE '^find: [0-9]+ descriptions, [0-9]+ sections in [0-9]+ docs$')"
check "F7b doc line" "1" "$(echo "$out" | grep -cE '^[^ ].* — .+')"
check "F7c section line" "1" "$(echo "$out" | grep -cE '^  .+ \([0-9]+–[0-9]+\) · [0-9]+ hits · [0-9]+: ')"

echo "== no HOME (H1) =="
P=$(setup h1); A="$P/docs/external/acme"; listing > "$P/e.tsv"
out=$(env -u HOME RD_NOW="$NOW" bash "$RD" checked "$A" "$P/e.tsv" "$P/docs" 2>&1; env -u HOME RD_NOW="$NOW" bash "$RD" due "$P/docs" 2>&1); rc=$?
check "H1 checked and due without HOME" "0:" "$rc:$out"

echo
echo "passed: $pass   failed: $fail   skipped: $skipped"
[ "$fail" -eq 0 ]
