#!/usr/bin/env bash
# find.sh — search the local copies of remote documents (PLUG-183). Sourced by remote.sh, never executed.
#
#   remote.sh find <term>… [--in <folder>]
#
# The other half of a search of all docs: docs-manager's `docs.sh find` searches the docs and every card
# (local and remote) and skips local copies; this searches only the copies, offline, and prints the queries
# that would search the provider. Neither calls the other: the skills run both with the same terms.
#
# **The output format is a contract with docs.sh find** (data, never code): the header, the doc line
# `<path> — <description>` and the section line `  <heading> (<first>–<last>) · <n> hits · <line>: <snippet>`.
# Both suites pin the same three patterns (F7 here). The section engine below is this plugin's own copy of
# docs-manager's (`find_sections`, and the awk helpers it needs): independence costs a copy, and a fix to one
# is checked against the other. A copy's doc line adds what makes it trustworthy or not:
# `(copy as of <copy-modified>[; STALE: …][; due: …])`.
#
# Exit: 0 a hit in a copy, 1 none (the provider queries are still printed), 2 bad usage.

FIND_MAX_SECTIONS=30
FIND_SNIPPET_CHARS=100

# AWK_FOLD, AWK_FENCE, AWK_CHARS — copied from docs-manager's lib.sh (PLUG-181): case folding for Latin-1,
# Greek and Cyrillic under LC_ALL=C, the code-fence rule, UTF-8 character count and cut.
AWK_FOLD='
function ord(c) { if (!ORDINIT) { for (i = 128; i < 256; i++) ORD[sprintf("%c", i)] = i; ORDINIT = 1 } return ORD[c] }
function lc(s,   out, n, i, c, d, b) {
  s = tolower(s); out = ""; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (c == "\303" || c == "\316" || c == "\320") {
      d = substr(s, i + 1, 1); b = ord(d)
      if (c == "\303" && b >= 128 && b <= 158 && b != 151) { out = out c sprintf("%c", b + 32); i++; continue }
      if (c == "\316" && b >= 145 && b <= 159) { out = out c sprintf("%c", b + 32); i++; continue }
      if (c == "\316" && b >= 160 && b <= 171 && b != 162) { out = out "\317" sprintf("%c", b - 32); i++; continue }
      if (c == "\320" && b >= 144 && b <= 159) { out = out c sprintf("%c", b + 32); i++; continue }
      if (c == "\320" && b >= 160 && b <= 175) { out = out "\321" sprintf("%c", b - 32); i++; continue }
      if (c == "\320" && b >= 128 && b <= 143) { out = out "\321" sprintf("%c", b + 16); i++; continue }
    }
    out = out c
  }
  return out
}'
AWK_FENCE='
function in_fence(line) {
  if (line ~ /^ *(```|~~~)/) { FENCE_OPEN = !FENCE_OPEN; return 1 }
  return FENCE_OPEN
}'
AWK_CHARS='
function chars(s,   t, n) { t = s; n = gsub(/[\200-\277]/, "", t); return length(s) - n }
function cut_chars(s, n,   i, k, b) {
  k = 0
  for (i = 1; i <= length(s); i++) {
    b = substr(s, i, 1)
    if (b !~ /[\200-\277]/) { if (k == n) return substr(s, 1, i - 1); k++ }
  }
  return s
}'

# find_sections <terms-file> <file>… -> `path<TAB>first<TAB>last<TAB>label<TAB>hits<TAB>line<TAB>snippet`
#
# A section is a heading and its lines; its own lines run to the next heading of any level, its full range
# to the next heading of the same or a higher level. A heading is reported when every term hits in its full
# range, unless a sub-section holds them all too and its own lines do not: the innermost section wins. The
# range printed is its own lines when every term is there, else the full range. A reported range swallows the headings inside it. Lines above the first
# heading are `(top)`; terms that meet only across the whole doc give `(whole doc)`. Frontmatter and the
# generated AUTO-INDEX block are not text.
find_sections() {
  local terms="$1"; shift
  LC_ALL=C awk -v termsfile="$terms" -v snip="$FIND_SNIPPET_CHARS" "$AWK_FOLD$AWK_FENCE$AWK_CHARS"'
  BEGIN { while ((getline t < termsfile) > 0) T[++nt] = lc(t) }
  function scan(a, b,   k, q, t, parts, seen, n) {
    split("", seen); n = 0; SC_N = 0; SC_FIRST = 0
    for (k = 1; k <= nhit; k++) if (HL[k] >= a && HL[k] <= b) {
      SC_N++; if (!SC_FIRST) SC_FIRST = k
      q = split(HM[k], parts, ",")
      for (t = 1; t < q; t++) if (!(parts[t] in seen)) { seen[parts[t]] = 1; n++ }
    }
    return n
  }
  function emit(a, b, label,   s) {
    scan(a, b)
    s = HS[SC_FIRST]; sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s)
    printf "%s\t%d\t%d\t%s\t%d\t%d\t%s\n", cur, a, b, label, SC_N, HL[SC_FIRST], cut_chars(s, snip)
  }
  function fullend(i,   j) {
    for (j = i + 1; j <= nh; j++) if (lev[j] <= lev[i]) return hl[j] - 1
    return last
  }
  function flush(   i, j, start, te, oe, fe, any, nr, a, b, ownall, inside, deeper) {
    if (cur == "" || !nhit) return
    start = fmend + 1; any = 0; nr = 0
    te = nh ? hl[1] - 1 : last
    if (te >= start && scan(start, te) == nt) { emit(start, te, "(top)"); any = 1 }
    for (i = 1; i <= nh; i++) {
      oe = (i < nh) ? hl[i + 1] - 1 : last
      fe = fullend(i)
      inside = 0
      for (j = 1; j <= nr; j++) if (hl[i] >= RA[j] && hl[i] <= RB[j]) inside = 1
      if (inside) continue
      if (scan(hl[i], fe) != nt) continue
      ownall = (scan(hl[i], oe) == nt)
      deeper = 0
      for (j = i + 1; j <= nh && hl[j] <= fe; j++) if (scan(hl[j], fullend(j)) == nt) { deeper = 1; break }
      if (deeper && !ownall) continue
      a = hl[i]; b = ownall ? oe : fe
      emit(a, b, ht[i]); any = 1; nr++; RA[nr] = a; RB[nr] = b
    }
    if (!any && scan(start, last) == nt) emit(start, last, "(whole doc)")
  }
  FNR == 1 {
    flush(); cur = FILENAME
    nh = 0; nhit = 0; last = 0; fmend = 0; infm = 0; skipidx = 0; FENCE_OPEN = 0
    if ($0 == "---") { infm = 1; next }
  }
  infm { if ($0 == "---") { infm = 0; fmend = FNR }; last = FNR; next }
  index($0, "<!-- AUTO-INDEX:START") == 1 { skipidx = 1 }
  skipidx { if (index($0, "<!-- AUTO-INDEX:END") == 1) skipidx = 0; last = FNR; next }
  {
    last = FNR
    if (!in_fence($0) && $0 ~ /^ *#+([ \t]|$)/) {
      h = $0; ind = h; sub(/[^ ].*$/, "", ind); sub(/^ +/, "", h)
      hs = h; sub(/[^#].*$/, "", hs)
      if (length(ind) <= 3 && length(hs) <= 6) {
        sub(/[ \t]+#+[ \t]*$/, "", h); sub(/[ \t]+$/, "", h)
        nh++; hl[nh] = FNR; lev[nh] = length(hs); ht[nh] = h
      }
    }
    low = lc($0); m = ""
    for (i = 1; i <= nt; i++) if (low ~ T[i]) m = m i ","
    if (m != "") { nhit++; HL[nhit] = FNR; HM[nhit] = m; HS[nhit] = $0 }
  }
  END { flush() }' "$@"
}

# attachment_of <path> <root> -> the nearest attachment folder at or above <path>'s folder; nothing if none
attachment_of() {
  local d root="${2%/}"
  d="$(dirname "$1")"
  while :; do
    if [ -f "$d/.source.md" ] && is_attachment "$d/.source.md"; then echo "$d"; return 0; fi
    [ "$d" = "$root" ] || [ "$d" = . ] || [ "$d" = / ] && return 0
    d="$(dirname "$d")"
  done
}

# copy_marks <card> <root> -> what decides whether a copy can be trusted: its version, STALE when the card
# or a check saw a newer one, `due:` when its attachment was not checked within its check-every
copy_marks() {
  local cm rm seen att last m
  cm="$(fm_field "$1" copy-modified)"; rm="$(fm_field "$1" remote-modified)"; seen="$(state_get "$2" seen "$1")"
  m="copy as of ${cm:-an unknown version}"
  [ "$cm" = "$rm" ] || m="$m; STALE: the card is from $rm"
  [ -z "$seen" ] || [ "$seen" = "$cm" ] || m="$m; STALE: the provider has $seen"
  att="$(attachment_of "$1" "$2")"
  if [ -n "$att" ]; then
    last="$(due_state "$att" "$2")"
    case "$last" in '') ;; never) m="$m; due: never checked" ;; *) m="$m; due: last checked $last" ;; esac
  fi
  printf '%s' "$m"
}

# provider_term <term> -> the term as full-text clauses (`a|b` -> `or`), quotes escaped; nothing for a term
# with other regular-expression syntax, which a provider's word search cannot express
provider_term() {
  local alt out="" n=0 ch
  local -a alts=()
  IFS='|' read -r -a alts <<< "$1"
  for alt in "${alts[@]}"; do
    [ -n "$alt" ] || return 0
    for ch in '\' '^' '$' '.' '*' '+' '?' '(' ')' '[' ']' '{' '}'; do
      case "$alt" in *"$ch"*) return 0 ;; esac
    done
    alt="$(printf '%s' "$alt" | awk '{ o = ""; for (i = 1; i <= length($0); i++) { c = substr($0, i, 1); o = o (c == "\047" ? "\\\047" : c) } printf "%s", o }')"
    [ "$n" -eq 0 ] || out="$out or "
    out="${out}fullText contains '$alt'"; n=$((n + 1))
  done
  if [ "$n" -gt 1 ]; then printf '(%s)' "$out"; else printf '%s' "$out"; fi
}

# find_report <hits> <descs-file> — the copy hits in docs.sh find's format (the contract above)
find_report() {
  printf '%s\n' "$1" | awk -F'\t' -v max="$FIND_MAX_SECTIONS" -v dfile="$2" '
    BEGIN { while ((getline l < dfile) > 0) { split(l, f, "\t"); desc[f[1]] = f[2] } }
    NF { ns++; P[ns] = $1; R[ns] = $4 " (" $2 "–" $3 ") · " $5 " hits · " $6 ": " $7; if (!($1 in docs)) { docs[$1] = 1; nds++ } }
    END {
      printf "find: 0 descriptions, %d sections in %d docs\nsections:\n", ns, nds
      for (i = 1; i <= ns && i <= max; i++) { if (P[i] != prev) { print P[i] " — " desc[P[i]]; prev = P[i] }; print "  " R[i] }
      if (ns > max) {
        for (j = i; j <= ns; j++) if (!(P[j] in rest)) { rest[P[j]] = 1; nrest++ }
        printf "… %d more sections in %d docs — narrow the terms or use --in <folder>\n", ns - max, nrest
      }
    }'
}

# provider_queries <root> <clauses> — one query per container attachment whose provider has a query language
provider_queries() {
  local d
  echo "provider queries (run when the local answer is not enough):"
  remote_attachments "$1" | while IFS= read -r d; do
    [ -n "$d" ] || continue
    [ -n "$(fm_field "$d/.source.md" remote-id)" ] || continue
    [ "$(provider_data "$(attachment_provider "$d")" query)" = drive ] || continue
    printf '  %s: %s%s\n' "$d" "$(drive_scope "$d")" "$2"
  done
  return 0
}

cmd_find() {
  local root="$ROOT_DEFAULT" t copy card terms descs hits clauses="" c left=""
  local -a term_list=() file_list=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --in) [ $# -ge 2 ] || { echo "Usage: remote.sh find <term>… [--in <folder>]" >&2; return 2; }; root="$2"; shift 2 ;;
      *) term_list+=("$1"); shift ;;
    esac
  done
  [ "${#term_list[@]}" -gt 0 ] || { echo "Usage: remote.sh find <term>… [--in <folder>]" >&2; return 2; }
  root="${root%/}"
  [ -d "$root" ] || { echo "No such folder: $root" >&2; return 2; }
  terms="$(mktemp)"; descs="$(mktemp)"
  for t in "${term_list[@]}"; do
    # grep -E, not awk: busybox awk takes a broken regex silently and matches it literally
    if [ "$(printf 'x\n' | grep -E -e "$t" >/dev/null 2>&1; echo $?)" = 2 ]; then
      echo "bad term: $t (not an extended regular expression)" >&2; rm -f "$terms" "$descs"; return 2
    fi
    printf '%s\n' "$t" >> "$terms"
    c="$(provider_term "$t")"
    if [ -n "$c" ]; then clauses="$clauses and $c"; else left="$left $t"; fi
  done

  while IFS= read -r copy; do
    [ -n "$copy" ] || continue
    card="${copy%.local.md}.md"; [ -f "$card" ] || continue
    printf '%s\t%s (%s)\n' "$copy" "$(fm_field "$card" description)" "$(copy_marks "$card" "$root")" >> "$descs"
    file_list+=("$copy")
  done < <(list_remote_copies "$root")
  hits=""; [ "${#file_list[@]}" -eq 0 ] || hits="$(find_sections "$terms" "${file_list[@]}")"

  if [ -n "$hits" ]; then find_report "$hits" "$descs"
  else echo "nothing in local copies under $root/ for: ${term_list[*]}"; fi
  [ -z "$clauses" ] || provider_queries "$root" "$clauses"
  [ -z "$left" ] || echo "left out of the provider query:$left (regular expressions; the provider matches words)"
  rm -f "$terms" "$descs"
  [ -n "$hits" ]
}
