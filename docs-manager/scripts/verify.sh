#!/usr/bin/env bash
# verify.sh — who wrote a doc, and who confirmed its current text (PLUG-214). Sourced by docs.sh, never executed.
#
#   docs.sh verify <doc>… --by <actor>   record a confirmation: the ONLY writer of `verified:`
#   docs.sh tiers [root]                 each doc's tier: human-reviewed / machine-confirmed / unverified
#
# Two optional frontmatter fields, named as in the Open Knowledge Format:
#   generated: { by: agent:claude, at: 2026-12-30T10:00:00Z }      who made the text, when its meaning last changed
#   verified:
#     - { by: human:jane, at: 2026-12-30T11:00:00Z, digest: 123 }  who confirmed it; every event is kept
#
# An event is **current** when its digest is the doc's (doc_digest) and it is not older than `generated.at`.
# One without a digest (written by another tool) goes by the dates alone. An event with no `by` or no
# readable `at` is ignored. The tier is derived from the current events and never stored.

# AWK_WHEN — awk `when(s)`: seconds of an ISO date or date-time (no zone: UTC), -1 when it is not one. Dates are
# compared by it, never as strings: `…T10:00Z` and `…T11:30+02:00` do not order as text.
AWK_WHEN='
function when(s,   d, y, m, t, sec, z, sgn, era, yoe, doy) {
  if (s !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) return -1
  y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
  if (m < 1 || m > 12 || d < 1 || d > 31) return -1
  t = substr(s, 11); sec = 0
  if (t != "") {
    if (t !~ /^[Tt ][0-9][0-9]:[0-9][0-9](:[0-9][0-9](\.[0-9]+)?)?([Zz]|[+-][0-9][0-9]:?[0-9][0-9])?$/) return -1
    if (substr(t, 2, 2) + 0 > 23 || substr(t, 5, 2) + 0 > 59) return -1
    sec = substr(t, 2, 2) * 3600 + substr(t, 5, 2) * 60
    if (substr(t, 7, 1) == ":") { z = substr(t, 8); sub(/[Zz+-].*$/, "", z); sec += z }
    if (match(t, /[+-][0-9][0-9]:?[0-9][0-9]$/)) {
      z = substr(t, RSTART); sgn = substr(z, 1, 1) == "-" ? 1 : -1; gsub(/[^0-9]/, "", z)
      sec += sgn * (substr(z, 1, 2) * 3600 + substr(z, 3, 2) * 60)
    }
  }
  if (m <= 2) y--
  era = int(y / 400); yoe = y - era * 400
  doy = int((153 * (m + (m > 2 ? -3 : 9)) + 2) / 5) + d - 1
  return (era * 146097 + yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy - 719468) * 86400 + sec
}'

# doc_digest <doc> -> a checksum of the text a person confirms. Left out, because a command changes them and
# the meaning stays: the frontmatter, generated blocks, blank lines, trailing blanks, and the destination of a
# link that is not a URL. Those go through the parser and the writer `move` and `split` use, so what they
# re-point is what is left out. The price: a link re-pointed by hand is not noticed.
doc_digest() {
  local text map
  text="$(mktemp)"; map="$(mktemp)"
  cat "$1" > "$text"
  md_link_dests "$1" | csort -u | awk '$0 != "" && $0 !~ /^[A-Za-z][A-Za-z0-9+.-]*:/ { print $0 "\t" }' > "$map"
  [ ! -s "$map" ] || apply_link_map "$text" "$map" RELINKED >/dev/null
  LC_ALL=C awk "$AWK_FENCE"'
    function put(s) { in_fence(s); sub(/[ \t\r]+$/, "", s); if (s != "") print s }
    NR == 1 && $0 == "---" { infm = 1; next }
    infm { if ($0 == "---") infm = 0; next }
    # a generated block is dropped once its END is seen; without one the lines are text
    held { hold[++held] = $0; if (index($0, "<!-- " kind ":END") == 1) held = 0; next }
    !FENCE_OPEN && /^<!-- AUTO-(INDEX|DIAGRAM):START/ {
      kind = ($0 ~ /^<!-- AUTO-INDEX/) ? "AUTO-INDEX" : "AUTO-DIAGRAM"; held = 1; hold[1] = $0; next
    }
    { put($0) }
    END { for (i = 1; i <= held; i++) put(hold[i]) }' "$text" | cksum | awk '{ print $1 }'
  rm -f "$text" "$map"
}

# doc_events <doc> -> `g|v<TAB>by<TAB>at<TAB>digest` for `generated` and each `verified` event, `-` when absent.
# Reads what fm_parse gives for each way YAML writes them: a flow map, a flow list of maps on one line, a
# block list of flow maps or of `- by:` / `at:` lines, a block map.
doc_events() {
  fm_parse "$1" | LC_ALL=C awk -F'\t' '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    function flush() {
      if (live) print tag "\t" (by == "" ? "-" : by) "\t" (at == "" ? "-" : at) "\t" (dg == "" ? "-" : dg)
      live = 0; by = ""; at = ""; dg = ""
    }
    function begin_event() { flush(); live = 1 }
    function pair(k, v) {
      v = trim(v); if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
      if (k == "by") by = v; else if (k == "at") at = v; else if (k == "digest") dg = v
    }
    function text(s,   n, i, p, c, shut) {
      s = trim(s)
      if (substr(s, 1, 1) == "{") { begin_event(); open = 1; s = substr(s, 2) } else if (!open) begin_event()
      shut = (substr(s, length(s), 1) == "}"); if (shut) s = substr(s, 1, length(s) - 1)
      n = split(s, p, ",")
      for (i = 1; i <= n; i++) { c = index(p[i], ":"); if (c) pair(trim(substr(p[i], 1, c - 1)), substr(p[i], c + 1)) }
      if (shut) open = 0
    }
    $2 != "generated" && $2 != "verified" { next }
    { t = ($2 == "generated") ? "g" : "v"; if (t != tag) { flush(); open = 0; tag = t } }
    $1 == "scalar" || $1 == "list" { text($3); next }
    $1 == "map" { if (!live) begin_event(); pair($3, $4) }
    END { flush() }'
}

# doc_tier <doc> -> `<tier><TAB><by><TAB><at><TAB><lapsed by><TAB><lapsed at>`, `-` when there is none.
# tier: human | machine | unverified | none (neither field, or nothing usable in them). by/at: the latest current
# event of that tier. lapsed: the latest event that no longer covers the text, when the tier is now lower for it.
doc_tier() {
  local events digest="-"
  events="$(doc_events "$1")"
  [ -n "$events" ] || { printf 'none\t-\t-\t-\t-\n'; return 0; }
  digest="$(doc_digest "$1")"
  printf '%s\n' "$events" | LC_ALL=C awk -F'\t' -v digest="$digest" "$AWK_WHEN"'
    $1 == "g" { gseen = 1; g = when($3); next }
    $2 != "-" && when($3) >= 0 { n++; by[n] = $2; at[n] = $3; w[n] = when($3); dg[n] = $4 }
    END {
      if (!gseen && !n) { print "none\t-\t-\t-\t-"; exit }
      cr = 0; lr = 0
      for (i = 1; i <= n; i++) {
        cur = (dg[i] == "-") ? (!gseen || g >= 0) : ((dg[i] "") == digest)
        if (gseen && g >= 0 && w[i] < g) cur = 0
        r = (by[i] ~ /^human:/) ? 2 : 1
        if (cur) { if (r > cr || (r == cr && w[i] >= w[ci])) { cr = r; ci = i } }
        else if (r > lr || (r == lr && w[i] >= w[li])) { lr = r; li = i }
      }
      printf "%s\t%s\t%s", (cr == 2 ? "human" : (cr == 1 ? "machine" : "unverified")), (cr ? by[ci] : "-"), (cr ? at[ci] : "-")
      if (lr > cr) print "\t" by[li] "\t" at[li]; else print "\t-\t-"
    }'
}

# tier_text <doc_tier record> -> how it reads to a person: "human-reviewed (human:jane, 2026-12-30)"
tier_text() {
  printf '%s\n' "$1" | awk -F'\t' '{
    t = $1 == "human" ? "human-reviewed" : ($1 == "machine" ? "machine-confirmed" : "unverified")
    d = ""; if ($2 != "-") d = $2 ", " substr($3, 1, 10)
    if ($4 != "-") d = d (d == "" ? "" : "; ") "confirmed by " $4 " on " substr($5, 1, 10) ", changed since"
    print t (d == "" ? "" : " (" d ")") }'
}

# verify_append <doc> <event> — add one event to `verified:`, every other byte of the file kept. Returns 1,
# writing nothing, when the field is written in a way it cannot extend safely.
verify_append() {
  local tmp n
  tmp="$(mktemp)"; cp -p "$1" "$tmp"      # cp first: the doc keeps its mode
  n="$(awk 'NR > 1 && $0 == "---" { print NR; exit }' "$1")"
  LC_ALL=C awk -v ev="$2" -v close_at="$n" "$AWK_FM_COMMENT"'
    function add() { print (ind == "" ? "  " : ind) "- " ev; done = 1; inlist = 0 }
    NR == close_at {
      if (inlist) add()
      if (!done) { print "verified:"; print "  - " ev }
      print; exit
    }
    inlist && /^[ \t]+-/ { if (ind == "") { ind = $0; sub(/-.*$/, "", ind) }; print; next }
    inlist && /^[ \t]*(#|$)/ { print; next }
    inlist && /^[ \t]/ { if (ind == "") exit 1; print; next }
    inlist && /^-/ { exit 1 }
    inlist { add() }
    /^verified[ \t]*:/ {
      c = index($0, ":"); rest = substr($0, c + 1); p = fm_cpos(rest)
      tail = p ? substr(rest, p) : ""; v = p ? substr(rest, 1, p - 1) : rest
      sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
      if (v == "") { inlist = 1; print; next }
      a = substr(v, 1, 1); z = substr(v, length(v), 1)
      if (a == "[" && z == "]") {
        v = substr(v, 1, length(v) - 1); sub(/[ \t]+$/, "", v)
        v = v (v == "[" ? "" : ", ") ev "]"
      } else if (a == "{" && z == "}") v = "[" v ", " ev "]"
      else exit 1
      print substr($0, 1, c) " " v tail; done = 1; next
    }
    { print }' "$1" > "$tmp" || { rm -f "$tmp"; return 1; }
  tail -n "+$((n + 1))" "$1" >> "$tmp"
  mv "$tmp" "$1"
}

# actor_ok <id> — one plain YAML scalar inside a flow map, or it would not read back as written
actor_ok() {
  case "$1" in human:|*:|*": "*|*" "|*[[:cntrl:]]*) return 1 ;; esac
  [ "$(printf '%s\n' "$1" | LC_ALL=C grep -c -E '^[A-Za-z0-9_]([A-Za-z0-9 ._@+/:-]|[^ -~])*$')" = 1 ]
}

verify_usage() { echo "Usage: docs.sh verify <doc>… --by <actor>   (a person: human:<id>, as they gave it; a tool: its name)" >&2; }

cmd_verify() {
  local by="" f now digest gen rc=0
  local -a docs=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --by) [ $# -ge 2 ] || { verify_usage; return 2; }; by="$2"; shift 2 ;;
      --*) verify_usage; return 2 ;;
      *) docs+=("$1"); shift ;;
    esac
  done
  [ "${#docs[@]}" -gt 0 ] || { verify_usage; return 2; }
  [ -n "$by" ] || { echo "verify: nothing written: say who confirmed it, with --by" >&2; verify_usage; return 2; }
  actor_ok "$by" || { echo "verify: nothing written: not an actor id: '$by'" >&2; return 2; }
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  # everything is checked before the first write
  for f in "${docs[@]}"; do
    [ -f "$f" ] || { echo "verify: no such doc: $f" >&2; return 1; }
    case "$f" in
      *.diagram.md) echo "verify: $f is a diagram source; use diagram bless" >&2; return 1 ;;
      *.md) ;;
      *) echo "verify: not a markdown doc: $f" >&2; return 1 ;;
    esac
    if is_card "$f" || is_remote_card "$f" || is_remote_copy "$f"; then
      echo "verify: $f is a card or a copy of an external file; its stamp says whether it is current" >&2; return 1
    fi
    awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { ok = 1; exit } END { exit ok ? 0 : 1 }' "$f" \
      || { echo "verify: no frontmatter in $f" >&2; return 1; }
    gen="$(doc_events "$f" | LC_ALL=C awk -F'\t' -v now="$now" "$AWK_WHEN"'$1 == "g" && when($3) > when(now) { print $3 }')"
    [ -z "$gen" ] || { echo "verify: $f: generated.at ($gen) is in the future; correct it first" >&2; return 1; }
  done
  for f in "${docs[@]}"; do
    digest="$(doc_digest "$f")"
    # a second confirmation of the same text by the same actor, while the first still counts, says nothing new
    if [ "$(doc_tier "$f" | cut -f2)" = "$by" ]; then echo "ALREADY VERIFIED: $f (by $by, unchanged since)"; continue; fi
    if verify_append "$f" "{ by: $by, at: $now, digest: $digest }"; then echo "VERIFIED: $f (by $by, $now)"
    else echo "verify: cannot add to verified: in $f; write it as an indented list of '- { by: …, at: … }'" >&2; rc=1; fi
  done
  return $rc
}

# cmd_tiers [root] — one line per doc, then the totals. Read-only, exit 0 whatever the tiers are.
cmd_tiers() {
  local root="${1:-$ROOT_DEFAULT}" dir kind path label href descf t
  [ -d "$root" ] || { echo "No such root: $root" >&2; return 1; }
  while IFS= read -r dir; do
    if [ -f "$dir/_index.md" ]; then      # a folder card counts only when it uses the fields
      t="$(doc_tier "$dir/_index.md")"
      case "$t" in none*) ;; *) printf '%s\t%s\n' "$dir/_index.md" "$(tier_text "$t")" ;; esac
    fi
    while IFS=$'\t' read -r kind path label href descf; do
      [ "$kind" = doc ] || continue
      printf '%s\t%s\n' "$path" "$(tier_text "$(doc_tier "$path")")"
    done < <(list_entries "$dir")
  done < <(docs_dirs "$root") | awk -F'\t' '
    { print $1 " — " $2; n++
      if (index($2, "human-reviewed") == 1) h++; else if (index($2, "machine-confirmed") == 1) m++; else u++
      if (index($2, ", changed since)")) c++ }
    END { printf "tiers: %d docs: %d human-reviewed, %d machine-confirmed, %d unverified; %d changed since a confirmation\n", n, h, m, u, c }'
}

# advice_verify <doc> <advice-verify value> -> findings: a confirmation the text has outgrown (any doc), and a
# doc that its folder card or its own frontmatter wants confirmed by a person (`advice-verify: human`)
advice_verify() {
  [ "$2" = human ] || [ "$(grep -c '^verified[[:space:]]*:' "$1")" != 0 ] || return 0
  doc_tier "$1" | awk -F'\t' -v f="$1" -v want="$2" '
    $4 != "-" { printf "%s\tverify\tADVICE verify: %s: confirmed by %s on %s, changed since — show what changed and ask for a new confirmation\n", f, f, $4, substr($5, 1, 10); next }
    want == "human" && $1 != "human" { printf "%s\tverify\tADVICE verify: %s: no person has confirmed it — ask for a review, then docs.sh verify\n", f, f }'
}
