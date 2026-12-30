#!/usr/bin/env bash
# find.sh — search the docs the way Claude reads them (PLUG-181). Sourced by docs.sh, never executed.
#
#   docs.sh find <term>… [--in <folder>]
#
# Each term is an extended regular expression, matched case-insensitively (Latin-1, Greek and Cyrillic too,
# through AWK_FOLD). A hit is reported as its doc, the doc's description, and the **section** to read with
# its line range, so a Read takes those lines instead of the whole file. Several terms must meet in one
# section — what a line-based grep cannot do. Descriptions of folders (their folder card) and of every
# listed entry are matched apart and printed first: the `_index` tree used to narrow the search.
#
# Read-only. Same walk (`docs_find`) and the same entry list (`list_entries`) as every other command, so it
# skips what they skip: dot-entries, git-ignored paths, diagram sources, local copies, external bytes.
#
# Exit: 0 something found, 1 nothing found, 2 bad usage.

FIND_MAX_SECTIONS=30
FIND_SNIPPET_CHARS=100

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

# find_descriptions <terms-file> <descs-file> -> the `path<TAB>description` lines every term matches
find_descriptions() {
  LC_ALL=C awk -F'\t' -v termsfile="$1" "$AWK_FOLD"'
    BEGIN { while ((getline t < termsfile) > 0) T[++nt] = lc(t) }
    { low = lc($2); for (i = 1; i <= nt; i++) if (low !~ T[i]) next; print }' "$2"
}

cmd_find() {
  local root="$ROOT_DEFAULT" t tiers dir kind path label href descf terms descs files hits matched
  local -a term_list=() file_list=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --in) [ $# -ge 2 ] || { echo "Usage: docs.sh find <term>… [--in <folder>]" >&2; return 2; }; root="$2"; shift 2 ;;
      *) term_list+=("$1"); shift ;;
    esac
  done
  [ "${#term_list[@]}" -gt 0 ] || { echo "Usage: docs.sh find <term>… [--in <folder>]" >&2; return 2; }
  root="${root%/}"
  [ -d "$root" ] || { echo "No such folder: $root" >&2; return 2; }

  terms="$(mktemp)"; descs="$(mktemp)"
  for t in "${term_list[@]}"; do
    # grep -E, not awk: busybox awk takes a broken regex silently and matches it literally
    if [ "$(printf 'x\n' | grep -E -e "$t" >/dev/null 2>&1; echo $?)" = 2 ]; then
      echo "bad term: $t (not an extended regular expression)" >&2; rm -f "$terms" "$descs"; return 2
    fi
    printf '%s\n' "$t" >> "$terms"
  done

  while IFS= read -r dir; do
    [ -n "$dir" ] || continue
    if [ -f "$dir/_index.md" ]; then
      printf '%s/\t%s\n' "$dir" "$(fm_field "$dir/_index.md" description)" >> "$descs"
      file_list+=("$dir/_index.md")
    fi
    while IFS=$'\t' read -r kind path label href descf; do
      case "$kind" in sub|ext-nocard) continue ;; esac
      printf '%s\t%s\n' "$descf" "$(fm_field "$descf" description)" >> "$descs"
      file_list+=("$descf")
    done <<EOF
$(list_entries "$dir")
EOF
  done <<EOF
$(docs_dirs "$root")
EOF

  matched="$(find_descriptions "$terms" "$descs")"
  hits=""; [ "${#file_list[@]}" -eq 0 ] || hits="$(find_sections "$terms" "${file_list[@]}")"
  if [ -z "$matched$hits" ]; then
    echo "nothing in $root/ for: ${term_list[*]}"
    echo "$root/ lists:"
    while IFS=$'\t' read -r kind path label href descf; do
      [ "$kind" = ext-nocard ] && continue
      [ "$descf" = - ] && continue
      [ "$kind" = sub ] && path="$path/"
      printf '  %s — %s\n' "$path" "$(fm_field "$descf" description)"
    done <<EOF
$(list_entries "$root")
EOF
    rm -f "$terms" "$descs"; return 1
  fi
  # a doc's tier, only for the docs shown, and only where a doc carries the fields (PLUG-214)
  tiers="$(mktemp)"
  while IFS= read -r path; do
    [ -f "$path" ] || continue
    t="$(doc_tier "$path")"
    case "$t" in none*) ;; *) printf '%s\t%s\n' "$path" "$(tier_text "$t")" ;; esac
  done > "$tiers" <<EOF
$(printf '%s\n%s\n' "$matched" "$hits" | cut -f1 | csort -u)
EOF
  find_format "$descs" "$matched" "$hits" "$tiers"
  rm -f "$terms" "$descs" "$tiers"
  return 0
}

# find_format <descs-file> <matched descriptions> <section records> <tiers-file> -> the report. A doc in the
# tiers file (`path<TAB>text`) has its tier in brackets after the description
find_format() {
  local m h; m="$(mktemp)"; h="$(mktemp)"
  printf '%s\n' "$2" | awk 'NF' > "$m"; printf '%s\n' "$3" | awk 'NF' > "$h"
  awk -F'\t' -v max="$FIND_MAX_SECTIONS" -v mfile="$m" -v hfile="$h" -v tfile="$4" '
    function tier(p) { return (p in T) ? " [" T[p] "]" : "" }
    FILENAME == ARGV[1] { desc[$1] = $2; next }
    END {
      while ((getline l < tfile) > 0) { split(l, f, "\t"); T[f[1]] = f[2] }
      nd = 0; while ((getline l < mfile) > 0) { md[++nd] = l }
      ns = 0; while ((getline l < hfile) > 0) { split(l, f, "\t"); ns++; P[ns] = f[1]; R[ns] = f[4] " (" f[2] "–" f[3] ") · " f[5] " hits · " f[6] ": " f[7]; if (!(f[1] in docs)) { docs[f[1]] = 1; nds++ } }
      printf "find: %d descriptions, %d sections in %d docs\n", nd, ns, nds
      if (nd) { print "descriptions:"; for (i = 1; i <= nd; i++) { split(md[i], f, "\t"); print "  " f[1] " — " f[2] tier(f[1]) } }
      if (ns) print "sections:"
      shown = 0; prev = ""
      for (i = 1; i <= ns && shown < max; i++) {
        if (P[i] != prev) { print P[i] " — " desc[P[i]] tier(P[i]); prev = P[i] }
        print "  " R[i]; shown++
      }
      if (ns > shown) {
        split("", rest); nrest = 0
        for (j = i; j <= ns; j++) if (!(P[j] in rest)) { rest[P[j]] = 1; nrest++ }
        printf "… %d more sections in %d docs — narrow the terms or use --in <folder>\n", ns - shown, nrest
      }
    }' "$1"
  rm -f "$m" "$h"
}
