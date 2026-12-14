#!/usr/bin/env bash
# Check every plugin's marketplace metadata before a release (PLUG-137):
#   - its description is at most MAX characters: a pitch, not a changelog;
#   - <plugin>/.claude-plugin/plugin.json and .claude-plugin/marketplace.json carry the
#     identical description and version;
#   - each of its skills' `description:` is at most SKILL_MAX characters, on one line: the session's skill
#     listing cuts a longer one (seen between 1257 and 1266), and the triggers after the cut never reach
#     the model (PLUG-139);
#   - its README has an `## Upgrading` section, and a major release (X.0.0, X >= 2) has its
#     `### X.0.0` entry there: what a project must do after updating (PLUG-150).
# Repo tooling, not a plugin: no plugin sources it.
#   bash scripts/check-descriptions.sh [repo-root]     exit 0 = all good, 1 = findings
set -uo pipefail

MAX=250
SKILL_MAX=1200
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd -P)}"
MARKET="$ROOT/.claude-plugin/marketplace.json"
[ -f "$MARKET" ] || { echo "check-descriptions: no $MARKET" >&2; exit 2; }

# One JSON string field's raw value from one line ("key": "value"), escapes kept as written.
field_awk='
function val(line, key,   re, s) {
  re = "\"" key "\"[ \t]*:[ \t]*\""
  if (!match(line, re)) return ""
  s = substr(line, RSTART + RLENGTH)
  if (!match(s, /^([^"\\]|\\.)*/)) return ""
  return substr(s, 1, RLENGTH)
}'

# marketplace.json → name<TAB>source<TAB>version<TAB>description, one plugin per line.
# Expects one field per line, as the file is written; a field missing reads as empty.
market_rows() {
  awk "$field_awk"'
    /"plugins"[ \t]*:/ { inp = 1; next }
    !inp { next }
    /"name"[ \t]*:/        { n = val($0, "name") }
    /"source"[ \t]*:/      { s = val($0, "source") }
    /"version"[ \t]*:/     { v = val($0, "version") }
    /"description"[ \t]*:/ { d = val($0, "description") }
    /^[ \t]*}/ { if (n != "") printf "%s\t%s\t%s\t%s\n", n, s, v, d; n = s = v = d = "" }
  ' "$MARKET"
}

# Top-level field of a plugin.json (first match; the nested author block has no such keys).
pj_field() { awk "$field_awk"' /"'"$2"'"[ \t]*:/ { print val($0, "'"$2"'"); exit }' "$1"; }

# Characters, not bytes: drop UTF-8 continuation bytes, so an em dash counts once on every target.
chars() { printf '%s' "$1" | LC_ALL=C tr -d '\200-\277' | wc -c | tr -d ' '; }

# upgrading_entry <readme> <version> -> 0 section present, entry present; 1 no section; 2 no entry.
# The section runs from `## Upgrading` to the next `## ` heading.
upgrading_entry() {
  awk -v v="$2" '
    /^## / { ins = ($0 == "## Upgrading"); if (ins) sec = 1; next }
    ins && ($0 == "### " v || index($0, "### " v " ") == 1) { ent = 1 }
    END { exit sec ? (ent ? 0 : 2) : 1 }
  ' "$1"
}

# major_release <version> -> 0 for X.0.0 with X >= 2; 1.0.0 is a first release, with nothing to upgrade
major_release() {
  case "$1" in *.0.0) [ "${1%%.*}" -ge 2 ] 2>/dev/null ;; *) return 1 ;; esac
}

rc=0; n=0
fail() { echo "FAIL $1: $2"; rc=1; }
rows="$(market_rows)"
while IFS=$'\t' read -r name src ver desc; do
  [ -n "$name" ] || continue
  n=$((n + 1))
  pj="$ROOT/${src#./}/.claude-plugin/plugin.json"
  len="$(chars "$desc")"
  [ "$len" -le "$MAX" ] || fail "$name" "marketplace description is $len characters (max $MAX)"
  if [ ! -f "$pj" ]; then fail "$name" "no ${src#./}/.claude-plugin/plugin.json"; continue; fi
  pdesc="$(pj_field "$pj" description)"; pver="$(pj_field "$pj" version)"
  [ "$pdesc" = "$desc" ] || fail "$name" "plugin.json description differs from marketplace.json"
  [ "$pver" = "$ver" ] || fail "$name" "version: plugin.json $pver, marketplace.json $ver"
  for sk in "$ROOT/${src#./}"/skills/*/SKILL.md; do
    [ -f "$sk" ] || continue
    sn="$(basename "$(dirname "$sk")")"
    sd="$(awk '/^---$/ { if (++f == 2) exit; next } f == 1 && /^description:/ { sub(/^description:[ \t]*/, ""); print; exit }' "$sk")"
    case "$sd" in ""|">"*|"|"*) fail "$name" "skill $sn description is not on one line"; continue ;; esac
    sl="$(chars "$sd")"
    [ "$sl" -le "$SKILL_MAX" ] || fail "$name" "skill $sn description is $sl characters (max $SKILL_MAX: the listing cuts the rest)"
  done
  readme="$ROOT/${src#./}/README.md"
  if [ ! -f "$readme" ]; then fail "$name" "no ${src#./}/README.md"; continue; fi
  upgrading_entry "$readme" "$ver"; u=$?
  if [ "$u" -eq 1 ]; then fail "$name" "README has no ## Upgrading section"
  elif [ "$u" -eq 2 ] && major_release "$ver"; then
    fail "$name" "major release $ver has no ### $ver entry under ## Upgrading"
  fi
done <<EOF
$rows
EOF

[ "$n" -gt 0 ] || { echo "check-descriptions: no plugins read from $MARKET" >&2; exit 2; }
[ "$rc" -eq 0 ] && echo "descriptions ok: $n plugins, each at most $MAX characters and in sync, skill descriptions at most $SKILL_MAX, Upgrading notes present"
exit "$rc"
