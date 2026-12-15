#!/usr/bin/env bash
# Tests for `docs.sh split` (PLUG-187): move headings out of an oversized doc into parts under
# `<doc>/`, re-pointing every link to an anchor that moved — in other docs, in the doc itself, in the
# parts — and reporting project-path mentions. Fake data only.
#
# Dual-target, like the other suites — run on the host (bash 3.2 + BSD) and in a container:
#
#   bash docs-manager/scripts/test/split.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 bash docs-manager/scripts/test/split.test.sh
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
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }                 # put <path> — body from stdin
tree_sum() { (cd "$1" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do printf '%s %s\n' "$f" "$(cksum < "$f")"; done); }
yn() { [ -e "$1" ] && echo yes || echo no; }
sp() { local d="$1"; shift; (cd "$d" && bash "$DOCS" split "$@" 2>&1); }   # sp <project> <args…>
line_of() { grep -nF -- "$2" "$1" | head -n 1 | cut -d: -f1; }    # line_of <file> <text>

# project <dir> — a guide with two `### Example` headings (slugs example and example-1), docs and code
# that point into it, and a task history folder.
project() {
    local R="$1"
    rm -rf "$R"
    put "$R/docs/_index.md" <<'EOF'
---
title: Docs
description: The docs
---

# Docs
EOF
    put "$R/docs/guide.md" <<'EOF'
---
title: Guide
description: The whole guide
---

# Guide

Intro. See the [schema](#the-scene-schema) and the [first example](#example).

## Scene

Scene text, see [setup](setup.md).

### The Scene schema

Schema text. Back to [scene](#scene).

```md
## Not a heading
```

### Example

Scene example.

## Render

Render text.

### Example

Render example. Up: [Scene schema](#the-scene-schema).
EOF
    put "$R/docs/setup.md" <<'EOF'
---
title: Setup
description: Setting it up
---

# Setup

The [schema](guide.md#the-scene-schema), the [render example](guide.md#example-1), the [guide](guide.md),
[render](guide.md#render).
EOF
    put "$R/README.md" <<'EOF'
# App

Schema: [here](docs/guide.md#the-scene-schema).
EOF
    put "$R/CLAUDE.md" <<'EOF'
# Rules

The schema rules are in docs/guide.md#the-scene-schema, not docs/guide.md#the-scene-schema-v2.
EOF
    put "$R/history/T-1.md" <<'EOF'
Wrote [schema](../docs/guide.md#the-scene-schema).
EOF
    printf 'Scene\tscene\tThe scene: what it holds\nScene > The Scene schema\tscene-schema\tThe Scene schema: its fields\n' > "$R/../plan-$(basename "$R").tsv"
}

echo "== outline =="

R="$TMP/p0"; project "$R"
before="$(tree_sum "$R")"
out="$(sp "$R" --outline docs/guide.md)"; rc=$?
check "O1 outline exits 0 and writes nothing" "0 same" "$rc $([ "$before" = "$(tree_sum "$R")" ] && echo same || echo changed)"
check "O2 a row per heading, with its path" "yes yes yes" \
  "$(has "$out" "$(printf '\t3\t')") $(has "$out" 'Scene > The Scene schema') $(has "$out" 'Render > Example')"
check "O3 a fenced line is no heading" "no" "$(has "$out" 'Not a heading')"
sch="$(echo "$out" | awk -F'\t' '$5 == "Scene > The Scene schema"')"
scn="$(echo "$out" | awk -F'\t' '$5 == "Scene"')"
check "O4 line, level; a subtree is at least its own text, a parent more than its child" "14 3 yes yes" \
  "$(echo "$sch" | cut -f1) $(echo "$sch" | cut -f2) $([ "$(echo "$sch" | cut -f3)" -ge "$(echo "$sch" | cut -f4)" ] && echo yes || echo no) $([ "$(echo "$scn" | cut -f3)" -gt "$(echo "$sch" | cut -f3)" ] && echo yes || echo no)"

echo "== dry run =="

R="$TMP/p1"; project "$R"
before="$(tree_sum "$R")"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p1.tsv" --folder-description 'Parts of the guide' --dry-run)"; rc=$?
check "D1 dry run exits 0 and writes nothing" "0 same" "$rc $([ "$before" = "$(tree_sum "$R")" ] && echo same || echo changed)"
check "D2 it names the parts and a renamed anchor" "yes yes yes" \
  "$(has "$out" 'PART: docs/guide/scene.md') $(has "$out" 'PART: docs/guide/scene-schema.md') $(has "$out" 'ANCHOR: docs/guide.md#example-1 -> docs/guide.md#example')"

out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p1.tsv" --dry-run)"; rc=$?
check "D3 without a folder description a dry run still previews, and says what is missing" "0 yes yes same" \
  "$rc $(has "$out" 'PART: docs/guide/scene.md') $(has "$out" 'folder-description') $([ "$before" = "$(tree_sum "$R")" ] && echo same || echo changed)"

echo "== split =="

R="$TMP/p2"; project "$R"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p2.tsv" --folder-description 'Parts of the guide' --skip history)"; rc=$?
G="$R/docs/guide.md"; S="$R/docs/guide/scene.md"; C="$R/docs/guide/scene-schema.md"
check "S1 split exits 0; parts written" "0 yes yes" "$rc $(yn "$S") $(yn "$C")"
check "S2 a part has frontmatter from the plan and its heading at the top" "title: Scene|description: \"The scene: what it holds\"|# Scene" \
  "$(sed -n 2p "$S")|$(sed -n 3p "$S")|$(sed -n 6p "$S")"
check "S3 the subtree is shifted up" "yes no" "$(grep -qx '## Example' "$S" && echo yes || echo no) $(grep -qx '### Example' "$S" && echo yes || echo no)"
check "S4 a carved-out child leaves a pointer in its parent" "yes" "$(grep -qF 'See [The Scene schema](scene-schema.md).' "$S" && echo yes || echo no)"
check "S5 a fenced line travels with its section, untouched" "yes" "$(grep -qx '## Not a heading' "$C" && echo yes || echo no)"
check "S6 a part's own links re-relativised; a same-doc anchor now in a sibling part" \
  "Scene text, see [setup](../setup.md).|Schema text. Back to [scene](scene.md#scene)." \
  "$(grep -F 'Scene text' "$S")|$(grep -F 'Schema text' "$C")"
check "S7 the hub keeps the rest, and lists the parts where they were" "yes yes no yes" \
  "$(grep -qx '## Render' "$G" && echo yes || echo no) $(grep -qx '### Example' "$G" && echo yes || echo no) $(grep -qx '## Scene' "$G" && echo yes || echo no) $(grep -qF -- '- [Scene](guide/scene.md)' "$G" && echo yes || echo no)"
check "S8 the parts list sits before Render" "yes" "$([ "$(line_of "$G" '- [Scene](guide/scene.md)')" -lt "$(line_of "$G" '## Render')" ] && echo yes || echo no)"
check "S9 the hub's own links follow the anchors" \
  "Intro. See the [schema](guide/scene-schema.md#the-scene-schema) and the [first example](guide/scene.md#example).|Render example. Up: [Scene schema](guide/scene-schema.md#the-scene-schema)." \
  "$(grep -F 'Intro.' "$G")|$(grep -F 'Render example' "$G")"
check "S10 another doc: moved anchor, and a de-dup suffix that changed" \
  "The [schema](guide/scene-schema.md#the-scene-schema), the [render example](guide.md#example), the [guide](guide.md),|[render](guide.md#render)." \
  "$(sed -n 8p "$R/docs/setup.md")|$(sed -n 9p "$R/docs/setup.md")"
check "S11 a root-level doc re-pointed" "Schema: [here](docs/guide/scene-schema.md#the-scene-schema)." "$(sed -n 3p "$R/README.md")"
check "S12 a path mention is reported, a longer one is not" "yes no" \
  "$(has "$out" 'REVIEW: CLAUDE.md:3 names docs/guide.md#the-scene-schema, now docs/guide/scene-schema.md#the-scene-schema') $(has "$out" 'scene-schema-v2, now')"
check "S13 a skipped folder is untouched" "Wrote [schema](../docs/guide.md#the-scene-schema)." "$(cat "$R/history/T-1.md")"
check "S14 the new folder has a card with the given description" "description: Parts of the guide" "$(sed -n 3p "$R/docs/guide/_index.md")"
lk="$(cd "$R" && bash "$DOCS" links docs 2>&1)"
check "S15 no broken link or anchor in docs/ afterwards" "" "$lk"
check "S16 the lock is released" "no" "$(yn "$R/.docs-manager-move.lock")"

echo "== a second split adds to the list =="

printf 'Render\trender\tRendering\n' > "$TMP/plan-r.tsv"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-r.tsv")"; rc=$?
check "T1 exits 0 (the folder exists: no description needed)" "0" "$rc"
check "T2 one parts list, both parts in doc order" "1|- [Scene](guide/scene.md)|- [Render](guide/render.md)" \
  "$(grep -c 'PARTS:START' "$G")|$(grep -F -- '- [' "$G" | sed -n 1p)|$(grep -F -- '- [' "$G" | sed -n 2p)"
check "T3 the renamed anchor follows again" "[render](guide/render.md#render)." "$(sed -n 9p "$R/docs/setup.md")"
lk="$(cd "$R" && bash "$DOCS" links docs 2>&1)"
check "T4 links still clean" "" "$lk"

echo "== refusals =="

R="$TMP/p3"; project "$R"
before="$(tree_sum "$R")"
same() { [ "$before" = "$(tree_sum "$R")" ] && echo same || echo changed; }
printf 'Scene > Nope\tx\tX\n' > "$TMP/bad1.tsv"
out="$(sp "$R" docs/guide.md --plan "$TMP/bad1.tsv" --folder-description d)"; rc=$?
check "R1 an unknown heading is refused" "1 yes same" "$rc $(has "$out" "no heading 'Scene > Nope'") $(same)"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p3.tsv")"; rc=$?
check "R2 a new folder without a description is refused" "1 yes same" "$rc $(has "$out" 'folder-description') $(same)"
printf 'Scene\tx\tA\nRender\tx\tB\n' > "$TMP/bad3.tsv"
out="$(sp "$R" docs/guide.md --plan "$TMP/bad3.tsv" --folder-description d)"; rc=$?
check "R3 two headings into one part are refused" "1 same" "$rc $(same)"
mkdir -p "$R/docs/guide"; printf 'x\n' > "$R/docs/guide/scene.md"; before="$(tree_sum "$R")"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p3.tsv")"; rc=$?
check "R4 an existing part is never overwritten" "1 yes same" "$rc $(has "$out" 'refusing to overwrite') $(same)"
printf 'Example\tx\tX\n' > "$TMP/bad5.tsv"
out="$(sp "$R" docs/guide.md --plan "$TMP/bad5.tsv")"; rc=$?
check "R5 a path that is no top-level heading is refused" "1 same" "$rc $(same)"
printf 'Scene\tbad/name\tX\n' > "$TMP/bad6.tsv"
out="$(sp "$R" docs/guide.md --plan "$TMP/bad6.tsv")"; rc=$?
check "R6 a part name with a slash is refused" "1 same" "$rc $(same)"
out="$(sp "$R" docs/guide.md)"; rc=$?
check "R7 no plan is a usage error" "2" "$rc"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p3.tsv" --bogus)"; rc=$?
check "R8 an unknown option is a usage error" "2 same" "$rc $(same)"
mkdir "$R/.docs-manager-move.lock"
out="$(sp "$R" docs/guide.md --plan "$TMP/plan-p0.tsv" --folder-description d)"; rc=$?
check "R9 a held lock refuses the run" "1 yes" "$rc $(has "$out" 'another move')"

echo
echo "split: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
