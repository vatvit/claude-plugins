#!/usr/bin/env bash
# Tests for docs.sh find (PLUG-181): a hit is reported as its doc, its description and the section to read,
# with that section's line range; several terms must meet in one section; descriptions are matched apart.
#
# Dual-target, like the other suites — run on the host (bash 3.2 + BSD) and in a container:
#
#   bash docs-manager/scripts/test/find.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 bash docs-manager/scripts/test/find.test.sh
set -uo pipefail

DOCS="$(cd "$(dirname "$0")/.." && pwd)/docs.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0

check() { # check <name> <expected> <actual>
    if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "  ok   $1"
    else fail=$((fail+1)); echo "  FAIL $1"; echo "         expected: [$2]"; echo "         actual:   [$3]"; fi
}
has() { echo "$1" | grep -qF -- "$2" && echo yes || echo no; }   # has <haystack> <needle>
count() { echo "$1" | grep -cF -- "$2"; }                          # count <haystack> <needle>

fresh() { rm -rf "$TMP/$1"; mkdir -p "$TMP/$1"; echo "$TMP/$1"; }
doc() { # doc <path> <description> — body from stdin
    mkdir -p "$(dirname "$1")"
    { printf -- '---\ntitle: t\ndescription: %s\n---\n' "$2"; cat; } > "$1"
}
card() { mkdir -p "$1"; printf -- '---\ntitle: t\ndescription: %s\n---\n\n# t\n' "$2" > "$1/_index.md"; }
find_() { local R="$1"; shift; bash "$DOCS" find "$@" --in "$R" 2>&1; }

# A doc whose line numbers the cases below rely on (frontmatter is lines 1–4):
#  5 # Guide            9 ## Retry           12 ### Backoff        15 ## Other
#  6                   10 Retry text here    13 backoff details    16 nothing to see
#  7 intro words       11                    14
#  8
guide() {
    printf '# Guide\n\nintro words\n\n## Retry\nRetry text here\n\n### Backoff\nbackoff details\n\n## Other\nnothing to see\n' \
      | doc "$1" "How the client retries a failed call"
}

echo "== sections (F1–F4) =="

R=$(fresh f1); card "$R" "The root of the docs set"; guide "$R/guide.md"
out=$(find_ "$R" retry); rc=$?
check "F1a doc and its description" "yes" "$(has "$out" "$R/guide.md — How the client retries a failed call")"
check "F1b section, its own lines, count, snippet" "yes" "$(has "$out" "## Retry (9–11) · 2 hits · 9: ## Retry")"
check "F1c exit 0" "0" "$rc"
out=$(find_ "$R" intro)
check "F2a the title heading's own lines" "yes" "$(has "$out" "# Guide (5–8) · 1 hits · 7: intro words")"
# flat.md:  5 lead words · 7 ## A · 8 alpha · 10 ## B · 11 beta
printf 'lead words\n\n## A\nalpha\n\n## B\nbeta\n' | doc "$R/flat.md" "A doc with no title heading"
check "F2b above the first heading: (top)" "yes" "$(has "$(find_ "$R" lead)" "(top) (5–6) · 1 hits · 5: lead words")"
out=$(find_ "$R" backoff)
check "F3a the innermost heading" "yes" "$(has "$out" "### Backoff (12–14) · 2 hits · 12: ### Backoff")"
check "F3b one line per section" "1" "$(count "$out" "(12–14)")"
out=$(find_ "$R" retry details)
check "F4a two terms, one in a sub-section: the range includes it" "yes" "$(has "$out" "## Retry (9–14) · 3 hits")"
check "F4b not the section holding one of them" "no" "$(has "$out" "### Backoff (12–14)")"
out=$(find_ "$R" intro nothing)
check "F4c terms across the title's sections: the title's range" "yes" "$(has "$out" "# Guide (5–16)")"
check "F4e no title, terms across sections: whole doc" "yes" "$(has "$(find_ "$R" alpha beta)" "(whole doc) (5–11)")"
# nested.md:  5 ## Parent · 6 apple · 7 ### Child · 8 apple banana
printf '## Parent\napple\n### Child\napple banana\n' | doc "$R/nested.md" "Nested sections for one case"
out=$(find_ "$R" apple banana)
check "F4f both terms in a sub-section: the sub-section, not its parent" "yesno" \
  "$(has "$out" "### Child (7–8)")$(has "$out" "## Parent (")"
out=$(find_ "$R" intro absent-word)
check "F4d a term found nowhere: no hit" "1" "$(echo "$out" | grep -c '^nothing in')"

echo "== descriptions (F5) =="

R=$(fresh f5); card "$R" "The root of the docs set"; card "$R/billing" "Invoices and payment terms"
doc "$R/billing/plan.md" "Subscription plans and their prices" </dev/null
out=$(find_ "$R" payment)
check "F5a a folder card's description" "yes" "$(has "$out" "$R/billing/ — Invoices and payment terms")"
out=$(find_ "$R" prices)
check "F5b a doc's description, no text hit" "yes" "$(has "$out" "$R/billing/plan.md — Subscription plans and their prices")"
check "F5c exit 0 on a description match alone" "0" "$(find_ "$R" prices >/dev/null; echo $?)"

echo "== case, Cyrillic, ERE (F6, F7) =="

R=$(fresh f6); card "$R" "Корінь документації проєкту"
printf '# Т\n\n## Привіт\nрядок ПРИВІТ тут\n' | doc "$R/uk.md" "Документ українською мовою тут"
out=$(find_ "$R" привіт)
check "F6a Cyrillic, any case, line numbers" "yes" "$(has "$out" "## Привіт (7–8) · 2 hits · 7: ## Привіт")"
out=$(find_ "$R" 'Retry|привіт')
check "F7 alternation" "yes" "$(has "$out" "## Привіт (7–8)")"

echo "== what is searched (F8, F9) =="

R=$(fresh f8); card "$R" "The root of the docs set"
printf '## Body\nplain\n' | doc "$R/fm.md" "Frontmatter holds the word zebra only"
printf '<!-- AUTO-INDEX:START — x -->\n- giraffe\n<!-- AUTO-INDEX:END -->\n' >> "$R/_index.md"
doc "$R/.hidden/x.md" "Hidden" <<'EOF'
giraffe zebra okapi
EOF
doc "$R/pic.diagram.md" "A diagram source" <<'EOF'
```mermaid
okapi
```
EOF
printf 'okapi\n' > "$R/spec.gdrive.local.md"
printf 'okapi inside a pdf\n' > "$R/spec.pdf"
printf '## Where to look\nlemur on page 3\n' | doc "$R/spec.pdf.md" "The vendor spec card"
out=$(find_ "$R" zebra)
check "F8a frontmatter is not text: listed once, as a description" "1" "$(count "$out" "fm.md — Frontmatter holds the word zebra only")"
check "F8b but its description matches" "yes" "$(has "$out" "$R/fm.md — Frontmatter holds the word zebra only")"
check "F8c AUTO-INDEX not searched" "1" "$(find_ "$R" giraffe >/dev/null; echo $?)"
check "F8d dot-folders, diagram sources, local copies, external bytes skipped" "1" "$(find_ "$R" okapi >/dev/null; echo $?)"
check "F8e an external file's card is searched" "yes" "$(has "$(find_ "$R" lemur)" "## Where to look (5–6)")"
R=$(fresh f9); card "$R" "The root of the docs set"
printf '## Code\n```\n## not a heading\nmarmot\n```\n' | doc "$R/c.md" "A doc with a code example"
check "F9 a # in a fence is no heading" "yes" "$(has "$(find_ "$R" marmot)" "## Code (5–9)")"

echo "== cap, nothing, errors, --in, snippet (F10–F14) =="

R=$(fresh f10); card "$R" "The root of the docs set"
i=0; while [ "$i" -lt 35 ]; do printf '## S%s\nwombat\n' "$i"; i=$((i+1)); done | doc "$R/many.md" "Many sections of one doc"
out=$(find_ "$R" wombat)
check "F10a at most 30 section lines" "30" "$(count "$out" "· 1 hits ·")"
check "F10b the rest counted" "yes" "$(has "$out" "… 5 more sections in 1 docs")"

R=$(fresh f11); card "$R" "The root of the docs set"; card "$R/ops" "Running the service in production"
doc "$R/readme.md" "What this docs set holds" </dev/null
out=$(find_ "$R" quokka); rc=$?
check "F11a exit 1" "1" "$rc"
check "F11b says so" "yes" "$(has "$out" "nothing in $R/ for: quokka")"
check "F11c lists the root's folders and docs" "yesyes" \
  "$(has "$out" "$R/ops/ — Running the service in production")$(has "$out" "$R/readme.md — What this docs set holds")"

check "F12a bad term: exit 2" "2" "$(find_ "$R" 'a(' >/dev/null 2>&1; echo $?)"
check "F12b bad term named" "yes" "$(has "$(find_ "$R" 'a(')" "bad term: a(")"
check "F12c missing folder: exit 2" "2" "$(bash "$DOCS" find x --in "$R/nope" >/dev/null 2>&1; echo $?)"
check "F12d no term: exit 2" "2" "$(bash "$DOCS" find --in "$R" >/dev/null 2>&1; echo $?)"

R=$(fresh f13); card "$R" "The root of the docs set"; card "$R/a" "Folder a"; card "$R/b" "Folder b"
printf '## X\nnumbat\n' | doc "$R/a/x.md" "Doc in folder a"; printf '## X\nnumbat\n' | doc "$R/b/x.md" "Doc in folder b"
out=$(find_ "$R/a" numbat)
check "F13 --in narrows" "yesno" "$(has "$out" "$R/a/x.md")$(has "$out" "$R/b/x.md")"

R=$(fresh f14); card "$R" "The root of the docs set"
line="тапір $(i=0; while [ $i -lt 120 ]; do printf 'ж'; i=$((i+1)); done)"
printf '## L\n%s\n' "$line" | doc "$R/l.md" "A doc with one long line"
snip=$(find_ "$R" тапір | grep '6: ' | sed 's/.*6: //')
check "F14a snippet cut at 100 characters" "100" "$(printf '%s' "$snip" | LC_ALL=C awk '{ t = $0; n = gsub(/[\200-\277]/, "", t); print length($0) - n }')"
check "F14b never inside a character" "$snip" "$(printf '%s' "$snip" | iconv -f UTF-8 -t UTF-8 2>/dev/null || echo broken)"

echo "== the format contract with remote-docs (F15) =="

# remote-docs' `remote.sh find` (local copies of remote documents) prints this same format, pinned by the
# same three patterns in its find.test.sh (F7), so one search of all docs reads both outputs alike (PLUG-183).
R=$(fresh f15); card "$R" "The root of the docs set"; guide "$R/guide.md"
out=$(find_ "$R" retry)
check "F15a header" "1" "$(echo "$out" | grep -cE '^find: [0-9]+ descriptions, [0-9]+ sections in [0-9]+ docs$')"
check "F15b doc line" "1" "$(echo "$out" | grep -cE '^[^ ].* — .+')"
check "F15c section line" "1" "$(echo "$out" | grep -cE '^  .+ \([0-9]+–[0-9]+\) · [0-9]+ hits · [0-9]+: ')"

echo
echo "passed: $pass   failed: $fail"
[ "$fail" -eq 0 ]
