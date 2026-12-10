#!/usr/bin/env bash
# Tests for docs.sh advice (PLUG-180): oversized docs, crowded folders and weak descriptions are advised,
# never failed; thresholds live in the folder cards (_index.md frontmatter) and are inherited.
#
# Dual-target, like the other suites — run on the host (bash 3.2 + BSD) and in a container:
#
#   bash docs-manager/scripts/test/advice.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 bash docs-manager/scripts/test/advice.test.sh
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
doc() { # doc <path> <description> [frontmatter line…] — body from stdin
    local f="$1" d="$2"; shift 2
    mkdir -p "$(dirname "$f")"
    { printf -- '---\ntitle: t\ndescription: %s\n' "$d"; for l in "$@"; do printf '%s\n' "$l"; done
      printf -- '---\n\n'; cat; } > "$f"
}
card() { # card <dir> <description> [frontmatter line…] — a folder card (_index.md)
    local d="$1" desc="$2"; shift 2
    mkdir -p "$d"
    { printf -- '---\ntitle: t\ndescription: %s\n' "$desc"; for l in "$@"; do printf '%s\n' "$l"; done
      printf -- '---\n\n# t\n'; } > "$d/_index.md"
}
rep() { local i=0; while [ "$i" -lt "$2" ]; do printf '%s' "$1"; i=$((i+1)); done; }  # rep <s> <n>
advice() { bash "$DOCS" advice "$1" 2>&1; }

echo "== doc size (A1, A2) =="

R=$(fresh a1)
card "$R" "The root of the docs set" "advice-doc-chars: 300"
{ printf '# Big\n\nintro\n\n## Small part\n%s\n\n## Large part\n%s\n\n## Middle part\n%s\n' \
    "$(rep x 20)" "$(rep y 200)" "$(rep z 100)"; } | doc "$R/big.md" "A doc that is far too big"
out=$(advice "$R"); rc=$?
check "A1a oversized doc reported" "yes" "$(has "$out" "ADVICE doc-chars: $R/big.md: ")"
check "A1b names the limit" "yes" "$(has "$out" "> 300 —")"
check "A1c largest section first" "yes" \
  "$(echo "$out" | grep 'doc-chars' | awk '{ l = index($0, "Large part"); m = index($0, "Middle part"); print (l && m > l) ? "yes" : "no" }')"
check "A1d exit 0 with findings" "0" "$rc"

# A2: Cyrillic is counted in characters. "абв\n" is 4 characters, 7 bytes.
R=$(fresh a2)
printf -- '---\ntitle: t\ndescription: Exactly at its limit here\n---\n' > "$R/at.md"
n_head=$(LC_ALL=C awk '{ c += length($0) + 1 } END { print c }' "$R/at.md")   # ASCII only so far
rep 'абв
' 10 >> "$R/at.md"                                                             # + 40 characters
limit=$((n_head + 40))
card "$R" "The root of the docs set" "advice-doc-chars: $limit"
out=$(advice "$R")
check "A2a exactly at the limit: no finding" "no" "$(has "$out" "doc-chars: $R/at.md")"
card "$R" "The root of the docs set" "advice-doc-chars: $((limit - 1))"
out=$(advice "$R")
check "A2b one character over: reported with its character count" "yes" "$(has "$out" "doc-chars: $R/at.md: $limit > $((limit - 1))")"

echo "== sections (A3) =="

R=$(fresh a3)
card "$R" "The root of the docs set" "advice-doc-sections: 2"
printf '# T\n\n## One\n\n## Two\n\n```\n## Not a heading\n```\n' | doc "$R/two.md" "Two sections and a code example"
printf '# T\n\n## One\n\n## Two\n\n## Three\n' | doc "$R/three.md" "Three sections in one document"
out=$(advice "$R")
check "A3a a fenced ## is no heading" "no" "$(has "$out" "doc-sections: $R/two.md")"
check "A3b three sections over two" "yes" "$(has "$out" "ADVICE doc-sections: $R/three.md: 3 > 2")"
check "A3c the headings are named" "yes" "$(has "$out" "One, Two, Three")"

echo "== crowded folder (A4) =="

R=$(fresh a4)
card "$R" "The root of the docs set" "advice-folder-files: 5"
card "$R/sub" "A sub-folder that does not count"
for n in how-to-a how-to-b how-to-c plan-x; do doc "$R/$n.md" "The document called $n here" </dev/null; done
printf 'x' > "$R/spec.pdf"; doc "$R/spec.pdf.md" "The vendor spec as a card" </dev/null
out=$(advice "$R")
check "A4a 5 entries (sub-folder, _index, the card's second file not counted): no finding" "no" "$(has "$out" "folder-files")"
printf -- '---\ntitle: t\ndescription: A remote spreadsheet on Drive\nremote-id: x\nremote-url: https://example.com/x\nremote-modified: 2026-01-01T00:00:00Z\n---\n' > "$R/sheet.gdrive.md"
out=$(advice "$R")
check "A4b a remote card counts: 6 > 5" "yes" "$(has "$out" "ADVICE folder-files: $R/: 6 > 5")"
check "A4c a group of three by first word" "yes" "$(has "$out" "how-* (3)")"
check "A4d no group of one" "no" "$(has "$out" "plan-*")"
R=$(fresh a4e)
card "$R" "The root of the docs set" "advice-folder-files: 1"
doc "$R/alpha.md" "The first of two unlike docs" </dev/null; doc "$R/beta.md" "The second of two unlike docs" </dev/null
out=$(advice "$R")
check "A4e no group: by description" "yes" "$(has "$out" "by what their descriptions say")"

echo "== descriptions (A5) =="

R=$(fresh a5)
card "$R" "The root of the docs set" "advice-desc-chars: 60"
printf -- '---\ntitle: t\n---\n' > "$R/none.md"
doc "$R/todo.md" "TODO" </dev/null
doc "$R/short.md" "Short one" </dev/null
doc "$R/long.md" "$(rep 'word ' 15)end" </dev/null
doc "$R/twin-a.md" "The same words in two docs" </dev/null
doc "$R/twin-b.md" "The same words in two docs" </dev/null
card "$R/folder" "TODO"
doc "$R/good.md" "A description that says enough" </dev/null
out=$(advice "$R")
check "A5a missing" "yes" "$(has "$out" "ADVICE desc: $R/none.md: missing")"
check "A5b TODO" "yes" "$(has "$out" "ADVICE desc: $R/todo.md: TODO")"
check "A5c too few words" "yes" "$(has "$out" "ADVICE desc: $R/short.md: 2 words < 4")"
check "A5d too long" "yes" "$(has "$out" "ADVICE desc: $R/long.md: 78 chars > 60")"
check "A5e duplicate, both named" "yesyes" \
  "$(has "$out" "ADVICE desc: $R/twin-a.md: same as $R/twin-b.md")$(has "$out" "ADVICE desc: $R/twin-b.md: same as $R/twin-a.md")"
check "A5f a sub-folder's folder card checked in its parent" "yes" "$(has "$out" "ADVICE desc: $R/folder/_index.md: TODO")"
check "A5g a good description: nothing" "no" "$(has "$out" "good.md")"

echo "== inheritance and excuses (A6, A7, A8) =="

R=$(fresh a6)
card "$R" "The root of the docs set" "advice-doc-sections: 1"
card "$R/inherits" "A folder that inherits the limit"
card "$R/overrides" "A folder that raises the limit" "advice-doc-sections: 5"
printf '## A\n\n## B\n' | doc "$R/inherits/d.md" "Two sections under an inherited limit"
printf '## A\n\n## B\n' | doc "$R/overrides/d.md" "Two sections under a raised limit"
out=$(advice "$R")
check "A6a inherited from the root folder card" "yes" "$(has "$out" "doc-sections: $R/inherits/d.md: 2 > 1")"
check "A6b overridden in a sub-folder" "no" "$(has "$out" "$R/overrides/d.md")"

R=$(fresh a7)
card "$R" "The root of the docs set" "advice-doc-sections: 1" "advice-folder-files: 1"
card "$R/archive" "Old material kept as it was" "advice: off"
card "$R/archive/deep" "Older material under the archive"
printf '## A\n\n## B\n' | doc "$R/archive/deep/d.md" "Two sections in an excused folder"
printf '## A\n\n## B\n' | doc "$R/archive/on.md" "Measured though its folder is off" "advice: on"
printf '## A\n\n## B\n' | doc "$R/own.md" "Excused in its own frontmatter" "advice: off"
doc "$R/archive/x.md" "TODO" </dev/null
out=$(advice "$R")
check "A7a an excused folder's subtree is not measured" "no" "$(has "$out" "$R/archive/deep/d.md")"
check "A7b nor described" "no" "$(has "$out" "$R/archive/x.md")"
check "A7c a doc's advice: on inside it is" "yes" "$(has "$out" "doc-sections: $R/archive/on.md")"
check "A7d a doc excused in its own frontmatter" "no" "$(has "$out" "$R/own.md")"
check "A7f nor counted" "no" "$(has "$out" "folder-files: $R/archive/")"
check "A7e excused counted" "yes" "$(has "$out" "excused: 1 folders, 1 docs")"

R=$(fresh a8)
card "$R" "The root of the docs set" "advice-doc-sections: 1" "advice-doc-chars: 0"
card "$R/bad" "A folder with a broken setting" "advice-doc-sections: lots"
card "$R/bad/deeper" "A folder under the broken one"
printf '## A\n\n## B\n%s\n' "$(rep x 20000)" | doc "$R/bad/d.md" "Two sections under a broken setting"
printf '## A\n\n## B\n' | doc "$R/bad/deeper/d.md" "Two sections under it again"
out=$(advice "$R")
check "A8a a bad value is reported once" "1" "$(count "$out" "ADVICE SETTING: $R/bad/_index.md: advice-doc-sections: lots")"
check "A8b the inherited value applies" "yes" "$(has "$out" "doc-sections: $R/bad/d.md: 2 > 1")"
check "A8c a threshold of 0 turns the metric off" "no" "$(has "$out" "doc-chars")"

echo "== defaults (A9) =="

R=$(fresh a9)
card "$R" "The root of the docs set"
printf '%s\n' "$(rep 'z' 15001)" | doc "$R/huge.md" "Over the default size of a doc"
printf '%s\n' "$(rep 'z' 14000)" | doc "$R/fine.md" "Under the default size of a doc"
out=$(advice "$R")
check "A9a default 15000 characters" "yes" "$(has "$out" "doc-chars: $R/huge.md: ")"
check "A9b under it: nothing" "no" "$(has "$out" "$R/fine.md")"
check "A9c the default limit is named" "yes" "$(has "$out" "> 15000 —")"

echo "== check (A10) =="

R=$(fresh a10)
doc "$R/a.md" "A clean doc that says what it holds" </dev/null
bash "$DOCS" index --write "$R" >/dev/null 2>&1
sed 's/^description: TODO$/description: The root of the docs set/' "$R/_index.md" > "$R/t" && mv "$R/t" "$R/_index.md"
out=$(bash "$DOCS" check "$R" 2>&1); rc=$?
check "A10a clean tree: output unchanged" "docs check: OK" "$out"
check "A10b clean tree: exit 0" "0" "$rc"
doc "$R/b.md" "TODO" </dev/null
bash "$DOCS" index --write "$R" >/dev/null 2>&1
out=$(bash "$DOCS" check "$R" 2>&1); rc=$?
check "A10c a finding: summary line" "yes" "$(has "$out" "advice: 1 findings (run: docs.sh advice)")"
check "A10d a finding: exit code unchanged" "0" "$rc"
check "A10e a finding: still OK" "yes" "$(has "$out" "docs check: OK")"

echo "== index keeps the settings (A11), dot-entries skipped (A12) =="

R=$(fresh a11)
card "$R" "The root of the docs set" "advice-doc-chars: 999   # a comment" "advice: on"
doc "$R/a.md" "A doc that says what it holds" </dev/null
bash "$DOCS" index --write "$R" >/dev/null 2>&1
check "A11 folder card keys kept by index --write" "yesyes" \
  "$(has "$(cat "$R/_index.md")" "advice-doc-chars: 999   # a comment")$(has "$(cat "$R/_index.md")" "advice: on")"

R=$(fresh a12)
card "$R" "The root of the docs set"
doc "$R/.hidden/x.md" "TODO" </dev/null
out=$(advice "$R")
check "A12 dot-entries skipped" "no" "$(has "$out" ".hidden")"

echo
echo "passed: $pass   failed: $fail"
[ "$fail" -eq 0 ]
