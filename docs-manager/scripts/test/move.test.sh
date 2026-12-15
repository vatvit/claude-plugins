#!/usr/bin/env bash
# Tests for `docs.sh move` (PLUG-184): move or rename docs inside a project and re-point every
# reference — links in every .md, reference definitions, a moved doc's own links — and report (or,
# with --rewrite-mentions, rewrite) the project-root paths named in other text. Fake data only.
#
# Dual-target, like the other suites — run on the host (bash 3.2 + BSD) and in a container:
#
#   bash docs-manager/scripts/test/move.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 bash docs-manager/scripts/test/move.test.sh
#
# The git case (history kept) needs a git binary; without one it is reported as skipped.
set -uo pipefail

DOCS="$(cd "$(dirname "$0")/.." && pwd)/docs.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0 skipped=0

check() { # check <name> <expected> <actual>
    if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "  ok   $1"
    else fail=$((fail+1)); echo "  FAIL $1"; echo "         expected: [$2]"; echo "         actual:   [$3]"; fi
}
skip() { skipped=$((skipped+1)); echo "  skip $1"; }
has() { echo "$1" | grep -qF -- "$2" && echo yes || echo no; }   # has <haystack> <needle>
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }                 # put <path> — body from stdin
tree_sum() { (cd "$1" && find . -type f ! -path './.git/*' | LC_ALL=C sort | while IFS= read -r f; do printf '%s %s\n' "$f" "$(cksum < "$f")"; done); }
yn() { [ -e "$1" ] && echo yes || echo no; }
mv_in() { local d="$1"; shift; (cd "$d" && bash "$DOCS" move "$@" 2>&1); }   # mv_in <project> <args…>

# project <dir> — a small docs tree, a README and CLAUDE.md at the root, code that names docs
# by their project path, and a task history folder.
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
description: How to use it
---

# Guide

See [setup](setup.md#ports), the [API](api/rest.md) and [home](https://example.com/x.md).
Back to the [README](../README.md). Same page: [top](#guide).
Reference style: [the setup][s].

[s]: setup.md#ports
EOF
    put "$R/docs/setup.md" <<'EOF'
---
title: Setup
description: Setting it up
---

# Setup

Read the [guide](guide.md) first. Gone: [old](missing.md).

## Ports

8080.
EOF
    put "$R/docs/api/rest.md" <<'EOF'
---
title: REST
description: The REST API
---

# REST

Setup is in [setup](../setup.md).
EOF
    put "$R/README.md" <<'EOF'
# App

Start with [setup](docs/setup.md#ports) and the [guide](docs/guide.md).
EOF
    put "$R/CLAUDE.md" <<'EOF'
# Rules

Ports are in `docs/setup.md`; the old copy `olddocs/setup.md` and `docs/setup.md.bak` are not it.
EOF
    put "$R/src/app.py" <<'EOF'
# ports: see docs/setup.md
# not this one: mydocs/setup.md, nor docs/setup.mdx
PORT = 8080
EOF
    put "$R/history/T-1.md" <<'EOF'
# T-1

Wrote [setup](../docs/setup.md) on day one; see docs/setup.md.
EOF
}

echo "== a doc moves =="

R="$TMP/p1"; project "$R"
out="$(mv_in "$R" docs/setup.md docs/ops/setup.md --skip history)"; rc=$?
check "M0 move exits 0" "0" "$rc"
check "M1 the file moved" "yes no" "$(yn "$R/docs/ops/setup.md") $(yn "$R/docs/setup.md")"
check "M2 inbound link keeps its anchor; untouched links byte-identical" \
  'See [setup](ops/setup.md#ports), the [API](api/rest.md) and [home](https://example.com/x.md).' \
  "$(sed -n 8p "$R/docs/guide.md")"
check "M3 a same-page and an unrelated link untouched" 'Back to the [README](../README.md). Same page: [top](#guide).' \
  "$(sed -n 9p "$R/docs/guide.md")"
check "M4 a reference definition is re-pointed" '[s]: ops/setup.md#ports' "$(tail -n 1 "$R/docs/guide.md")"
check "M5 the moved doc's own links re-relativised; a dead one left as written" \
  'Read the [guide](../guide.md) first. Gone: [old](missing.md).' "$(sed -n 8p "$R/docs/ops/setup.md")"
check "M6 deeper and root-level docs re-pointed" "Setup is in [setup](../ops/setup.md).|Start with [setup](docs/ops/setup.md#ports) and the [guide](docs/guide.md)." \
  "$(sed -n 8p "$R/docs/api/rest.md")|$(sed -n 3p "$R/README.md")"
check "M7 a path in code is reported, not rewritten" "yes yes" \
  "$(has "$out" 'REVIEW: src/app.py:1 names docs/setup.md, now docs/ops/setup.md') $(has "$(cat "$R/src/app.py")" '# ports: see docs/setup.md')"
check "M8 a path in markdown text is reported" "yes" "$(has "$out" 'REVIEW: CLAUDE.md:3 names docs/setup.md, now docs/ops/setup.md')"
check "M9 a longer name is no mention" "1 1" "$(echo "$out" | grep -c 'REVIEW: src/app.py') $(echo "$out" | grep -c 'REVIEW: CLAUDE.md')"
check "M10 a skipped folder is not touched or reported" "Wrote [setup](../docs/setup.md) on day one; see docs/setup.md.|no" \
  "$(sed -n 3p "$R/history/T-1.md")|$(has "$out" 'history/')"
check "M11 the docs index is regenerated" "yes" "$(grep -q 'ops/' "$R/docs/_index.md" && echo yes || echo no)"
check "M12 the dead link is still reported" "yes" "$(has "$out" 'missing.md')"

echo "== --rewrite-mentions =="

R="$TMP/p2"; project "$R"
out="$(mv_in "$R" docs/setup.md docs/ops/setup.md --rewrite-mentions)"; rc=$?
check "W1 exits 0" "0" "$rc"
check "W2 a bounded mention in code is rewritten" "# ports: see docs/ops/setup.md" "$(sed -n 1p "$R/src/app.py")"
check "W3 longer names untouched" "# not this one: mydocs/setup.md, nor docs/setup.mdx" "$(sed -n 2p "$R/src/app.py")"
check "W4 markdown text: the mention rewritten, longer names kept" \
  'Ports are in `docs/ops/setup.md`; the old copy `olddocs/setup.md` and `docs/setup.md.bak` are not it.' "$(sed -n 3p "$R/CLAUDE.md")"
check "W5 a rewrite is said" "yes" "$(has "$out" 'REWROTE: src/app.py')"
check "W6 without --skip, history follows too" "Wrote [setup](../docs/ops/setup.md) on day one; see docs/ops/setup.md." "$(sed -n 3p "$R/history/T-1.md")"

echo "== a batch and a folder =="

R="$TMP/p3"; project "$R"
out="$(mv_in "$R" docs/guide.md docs/a/guide.md docs/setup.md docs/b/setup.md)"; rc=$?
check "B1 a batch exits 0" "0" "$rc"
check "B2 two docs moved together point at each other" "Read the [guide](../a/guide.md) first. Gone: [old](missing.md).|See [setup](../b/setup.md#ports), the [API](../api/rest.md) and [home](https://example.com/x.md)." \
  "$(sed -n 8p "$R/docs/b/setup.md")|$(sed -n 8p "$R/docs/a/guide.md")"

R="$TMP/p4"; project "$R"
out="$(mv_in "$R" docs/api docs/ref/api)"; rc=$?
check "F1 a folder moves" "0 yes no" "$rc $(yn "$R/docs/ref/api/rest.md") $(yn "$R/docs/api")"
check "F2 links into the folder and out of it re-pointed" "See [setup](setup.md#ports), the [API](ref/api/rest.md) and [home](https://example.com/x.md).|Setup is in [setup](../../setup.md)." \
  "$(sed -n 8p "$R/docs/guide.md")|$(sed -n 8p "$R/docs/ref/api/rest.md")"

R="$TMP/p5"; project "$R"
printf '%%PDF-1.4 fake' | put "$R/docs/spec.pdf"
put "$R/docs/spec.pdf.md" <<'EOF'
---
title: Spec
description: Vendor spec
---
EOF
printf 'See the [spec](spec.pdf).\n' >> "$R/docs/setup.md"
out="$(mv_in "$R" docs/spec.pdf docs/external/spec.pdf)"; rc=$?
check "E1 an external file takes its card along" "0 yes yes no" \
  "$rc $(yn "$R/docs/external/spec.pdf") $(yn "$R/docs/external/spec.pdf.md") $(yn "$R/docs/spec.pdf.md")"
check "E2 the link to it re-pointed" "See the [spec](external/spec.pdf)." "$(tail -n 1 "$R/docs/setup.md")"

R="$TMP/p6"; project "$R"
printf 'docs/setup.md\tdocs/how to (v2).md\n' > "$TMP/plan.tsv"
out="$(mv_in "$R" --plan "$TMP/plan.tsv")"; rc=$?
check "L1 --plan moves; a name with spaces is written as <…>" "0|Start with [setup](<docs/how to (v2).md#ports>) and the [guide](docs/guide.md)." \
  "$rc|$(sed -n 3p "$R/README.md")"

echo "== --also =="

R="$TMP/p7"; project "$R"
put "$TMP/memory/notes.md" <<'EOF'
The ports doc is docs/setup.md.
EOF
before="$(cksum < "$TMP/memory/notes.md")"
out="$(mv_in "$R" docs/setup.md docs/ops/setup.md --also "$TMP/memory" --rewrite-mentions)"; rc=$?
check "A1 a mention outside the project is reported" "yes" "$(has "$out" "REVIEW: $TMP/memory/notes.md:1 names docs/setup.md, now docs/ops/setup.md")"
check "A2 and never written" "$before" "$(cksum < "$TMP/memory/notes.md")"

echo "== refusals =="

R="$TMP/p8"; project "$R"
before="$(tree_sum "$R")"
same() { [ "$before" = "$(tree_sum "$R")" ] && echo same || echo changed; }
out="$(mv_in "$R" docs/nope.md docs/x.md)"; rc=$?
check "R1 a missing source is refused, nothing changed" "1 yes same" "$rc $(has "$out" 'no such file') $(same)"
out="$(mv_in "$R" docs/setup.md docs/guide.md)"; rc=$?
check "R2 an existing destination is refused" "1 yes same" "$rc $(has "$out" 'refusing to overwrite') $(same)"
out="$(mv_in "$R" docs/setup.md ../out.md)"; rc=$?
check "R3 a path outside the project is refused" "1 yes same" "$rc $(has "$out" 'inside the project') $(same)"
out="$(mv_in "$R" docs/setup.md docs/x.md docs/guide.md docs/x.md)"; rc=$?
check "R4 two sources to one destination refused, even when the first is fine" "1 same" "$rc $(same)"
out="$(mv_in "$R" docs/setup.md)"; rc=$?
check "R5 an odd number of paths is a usage error" "2 same" "$rc $(same)"
out="$(mv_in "$R" --frobnicate docs/setup.md docs/x.md)"; rc=$?
check "R6 an unknown option is a usage error" "2 same" "$rc $(same)"
out="$(mv_in "$R")"; rc=$?
check "R7 nothing to move is a usage error" "2" "$rc"
mkdir "$R/.docs-manager-move.lock"
out="$(mv_in "$R" docs/setup.md docs/x.md)"; rc=$?
check "R8 a held lock refuses the run" "1 yes" "$rc $(has "$out" 'another move')"
rmdir "$R/.docs-manager-move.lock"
check "R9 nothing changed by any refusal" "same" "$(same)"
mv_in "$R" docs/setup.md docs/x.md >/dev/null
check "R10 the lock is released after a run" "no" "$(yn "$R/.docs-manager-move.lock")"

echo "== links: reference definitions =="

R="$TMP/p9"; project "$R"
printf '\n[gone]: nowhere.md\n' >> "$R/docs/setup.md"
out="$(cd "$R" && bash "$DOCS" links docs 2>&1)"
check "K1 a dead reference definition is a broken link" "yes" "$(has "$out" 'nowhere.md')"

echo "== git =="

if command -v git >/dev/null 2>&1; then
    R="$TMP/g1"; project "$R"
    (cd "$R" && git init -q && git add -A && git -c user.email=t@example.com -c user.name=t commit -qm init)
    out="$(mv_in "$R" docs/setup.md docs/ops/setup.md)"; rc=$?
    st="$(cd "$R" && git status --porcelain)"
    check "G1 a tracked doc moves with git mv" "0 yes" "$rc $(echo "$st" | grep -q '^R. docs/setup.md -> docs/ops/setup.md' && echo yes || echo no)"
    check "G2 the lock lives in the git dir, and is gone" "no no" "$(yn "$R/.git/docs-manager-move.lock") $(yn "$R/.docs-manager-move.lock")"
else
    skip "G1-G2 no git binary"
fi

echo
echo "move: $pass passed, $fail failed, $skipped skipped"
[ "$fail" -eq 0 ]
