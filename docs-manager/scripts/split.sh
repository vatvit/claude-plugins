#!/usr/bin/env bash
# split.sh — move headings out of an oversized doc into parts, re-pointing every anchor (PLUG-187).
# Sourced by docs.sh, never executed. Relies on lib.sh and move.sh being sourced first.
#
#   docs.sh split --outline <doc>
#   docs.sh split <doc> --plan <tsv> [--folder-description <text>] [--dry-run] [--skip <path>]…
#                 [--also <dir>]… [--rewrite-mentions]
#
# The script does the mechanics; what moves, the parts' names and descriptions are Claude's plan:
#
#   heading path<TAB>part<TAB>description        one row per part, e.g.  Scene > Schema<TAB>schema<TAB>…
#
# A heading path is the heading texts from the top, joined by " > ", as `--outline` prints them; a doc's
# one `#` title is left out of every path. Each part becomes `<doc-dir>/<doc-name>/<part>.md`: frontmatter
# from the plan, the heading as its `#`, the subtree shifted up with it. A heading inside another moved one
# becomes its own part and leaves a pointer in its parent. The doc stays where it is as the hub: its
# frontmatter, intro and unmoved headings, plus a list of the parts where they were, so a link to the doc
# itself stays valid and only the moved anchors change.

PARTS_START="<!-- PARTS:START — written by docs.sh split; one doc per moved section -->"
PARTS_END="<!-- PARTS:END -->"

# split_headings <doc> -> one record per ATX heading outside fences and frontmatter:
#   line<TAB>level<TAB>end<TAB>own<TAB>subtree<TAB>path<TAB>text<TAB>title
# end: the subtree's last line; own / subtree: characters (AWK_CHARS) of the heading's own text and of its
# whole subtree; title: 1 for the doc's one `#` heading, which no path includes.
split_headings() {
  LC_ALL=C awk "$AWK_FENCE$AWK_ATX$AWK_CHARS"'
    NR == 1 && $0 == "---" { fm = 1; next }
    fm { if ($0 == "---") fm = 0; next }
    {
      c = chars($0) + 1
      if (in_fence($0)) { size[cur] += c; next }
      if ((lv = atx($0))) { n++; L[n] = NR; V[n] = lv; T[n] = ATX_TEXT; cur = n; if (lv == 1) ones++ }
      size[cur] += c
    }
    END {
      title = (ones == 1 && V[1] == 1) ? 1 : 0
      sp = 0
      for (k = 1; k <= n; k++) {
        E[k] = NR; sub_[k] = 0
        for (j = k + 1; j <= n; j++) if (V[j] <= V[k]) { E[k] = L[j] - 1; break }
        for (j = k; j <= n && L[j] <= E[k]; j++) sub_[k] += size[j]
        while (sp > 0 && V[st[sp]] >= V[k]) sp--
        p = ""
        for (i = 1; i <= sp; i++) if (!(title && st[i] == 1)) p = p T[st[i]] " > "
        p = p T[k]
        st[++sp] = k
        printf "%d\t%d\t%d\t%d\t%d\t%s\t%s\t%d\n", L[k], V[k], E[k], size[k], sub_[k], p, T[k], (title && k == 1)
      }
    }' "$1"
}

# split_resolve <headings> <plan> -> `line<TAB>level<TAB>end<TAB>part<TAB>text<TAB>description` per plan row,
# in doc order; every problem with the plan on stderr and a non-zero status. The awk emits typed records
# (`R` a row, `E` a problem) so that no awk has to write to stderr.
split_resolve() {
  local recs; recs="$(mktemp)"
  awk -F'\t' -v hf="$1" '
    BEGIN { while ((getline l < hf) > 0) { split(l, h, "\t"); n++; HL[n] = h[1]; HV[n] = h[2]; HE[n] = h[3]; HP[n] = h[6]; HT[n] = h[7]; HI[n] = h[8] } }
    $0 == "" || /^#/ { next }
    {
      path = $1; part = $2; desc = $3; sub(/\.md$/, "", part)
      m = 0; for (k = 1; k <= n; k++) if (HP[k] == path) { m++; at = k }
      if (m == 0) { printf "E\tSPLIT: no heading '\''%s'\'' (paths as docs.sh split --outline prints them)\n", path ; bad = 1; next }
      if (m > 1)  { printf "E\tSPLIT: two headings are '\''%s'\''; rename one first\n", path ; bad = 1; next }
      if (HI[at]) { printf "E\tSPLIT: '\''%s'\'' is the doc'\''s title; it stays in the doc\n", path ; bad = 1; next }
      if (part !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) { printf "E\tSPLIT: part name '\''%s'\'': letters, digits, . _ - only\n", $2 ; bad = 1; next }
      if (desc == "" || desc == "TODO") { printf "E\tSPLIT: part '\''%s'\'' needs a description\n", part ; bad = 1; next }
      if (part in seenp) { printf "E\tSPLIT: part '\''%s'\'' named twice: one heading per part\n", part ; bad = 1; next }
      if (at in seenh)   { printf "E\tSPLIT: '\''%s'\'' planned twice\n", path ; bad = 1; next }
      seenp[part] = 1; seenh[at] = 1
      printf "R\t%d\t%d\t%d\t%s\t%s\t%s\n", HL[at], HV[at], HE[at], part, HT[at], desc
    }' "$2" > "$recs"
  awk -F'\t' '$1 == "E" { print substr($0, 3) }' "$recs" >&2
  if grep -q '^E' "$recs"; then rm -f "$recs"; return 1; fi
  awk -F'\t' '$1 == "R" { print substr($0, 3) }' "$recs" | csort -t "$(printf '\t')" -k1,1n
  rm -f "$recs"
}

# split_cut <doc> <resolved> <outdir> <partsdir-from-doc> -> writes <outdir>/hub, <outdir>/<part>.md and
# <outdir>/prov (`file<TAB>new line<TAB>old line`, 0 for a generated line). Each line belongs to the
# innermost planned heading around it, or to the hub.
split_cut() {
  LC_ALL=C awk -v rf="$2" -v od="$3" -v rel="$4" -v ps="$PARTS_START" -v pe="$PARTS_END" "$AWK_FENCE$AWK_ATX"'
    function dest(p) { return (p ~ /[ ()]/) ? "<" p ">" : p }
    # yq(s) -> s as a YAML scalar: double-quoted, with `\` and `"` escaped by a character loop (busybox reads a
    # backslash in a gsub replacement differently), when it holds `:` or `#` or starts with an indicator
    function yq(s,   i, c, o) {
      if (!(s ~ /[:#]/ || index("[]{}&*!|>%@`-\"" sprintf("%c", 39), substr(s, 1, 1)) || s ~ /^ / || s ~ / $/)) return s
      o = ""; for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); o = o ((c == "\\" || c == "\"") ? "\\" c : c) }
      return "\"" o "\""
    }
    function out(f, s, old) { print s > (od "/" f); NL[f]++; print f "\t" NL[f] "\t" old > (od "/prov") }
    function file(k) { return k ? R_part[k] ".md" : "hub" }
    function owner(ln,   k, best, w) { best = 0; w = 0
      for (k = 1; k <= m; k++) if (R_line[k] <= ln && ln <= R_end[k] && (!best || R_end[k] - R_line[k] < w)) { best = k; w = R_end[k] - R_line[k] }
      return best }
    function items(   k) { for (k = 1; k <= m; k++) if (!parent[k]) out("hub", "- [" R_text[k] "](" dest(rel "/" R_part[k] ".md") ")", 0) }
    BEGIN {
      while ((getline l < rf) > 0) { split(l, r, "\t"); m++; R_line[m] = r[1]; R_level[m] = r[2]; R_end[m] = r[3]; R_part[m] = r[4]; R_text[m] = r[5]; R_desc[m] = r[6] }
      for (k = 1; k <= m; k++) { parent[k] = 0; w = 0
        for (j = 1; j <= m; j++) if (j != k && R_line[j] <= R_line[k] && R_end[k] <= R_end[j] && (!parent[k] || R_end[j] - R_line[j] < w)) { parent[k] = j; w = R_end[j] - R_line[j] } }
      while ((getline l < (od "/doc")) > 0) if (l == ps) had = 1
      close(od "/doc")
      printf "" > (od "/prov"); printf "" > (od "/hub")
    }
    {
      fence = in_fence($0)
      k = owner(NR)
      if (k && NR == R_line[k]) {
        if (parent[k]) { out(file(parent[k]), "See [" R_text[k] "](" dest(rel "/" R_part[k] ".md") ").", 0); out(file(parent[k]), "", 0) }
        else if (!had && !listed) { out("hub", ps, 0); items(); out("hub", pe, 0); out("hub", "", 0); listed = 1 }
        f = file(k)
        out(f, "---", 0); out(f, "title: " yq(R_text[k]), 0); out(f, "description: " yq(R_desc[k]), 0); out(f, "---", 0); out(f, "", 0)
      }
      if (!k) {
        if (had && $0 == pe && !listed) { items(); listed = 1 }
        out("hub", $0, NR); next
      }
      s = $0
      if (!fence && (lv = atx(s))) {
        nl = lv - (R_level[k] - 1); if (nl < 1) nl = 1
        ind = s; sub(/[^ ].*$/, "", ind); s = substr(s, length(ind) + 1); sub(/^#+/, "", s)
        h = ""; for (i = 0; i < nl; i++) h = h "#"
        s = ind h s
      }
      out(file(k), s, NR)
    }' "$od/doc"
}

# split_anchor_map <doc> <outdir> <partsdir> -> `old fragment<TAB>new file<TAB>new fragment` for every anchor
# of <doc> whose file or fragment changed. The new slugs come from md_anchors on each output, so de-dup
# suffixes are GitHub's; old and new are joined through the line each came from.
split_anchor_map() {
  local doc="$1" od="$2" pd="$3" f
  {
    md_anchors "$od/doc" n | awk -F'\t' '{ print "O\t" $1 "\t" $2 }'
    awk -F'\t' '{ print "P\t" $0 }' "$od/prov"
    for f in "$od"/hub "$od"/*.md; do
      [ -f "$f" ] || continue
      md_anchors "$f" n | awk -F'\t' -v f="$(basename "$f")" '{ print "N\t" f "\t" $1 "\t" $2 }'
    done
  } | awk -F'\t' -v doc="$doc" -v pd="$pd" '
    $1 == "P" { P[$2, $3] = $4; next }
    $1 == "N" { o = P[$2, $3]; if (o == "" || o == 0) next
                key = (substr($4, 1, 2) == "s:") ? o SUBSEP "s" : o SUBSEP $4
                NF_[key] = $2; NV[key] = substr($4, 3); next }
    $1 == "O" { n++; OL[n] = $2; OA[n] = $3 }
    END {
      for (i = 1; i <= n; i++) {
        key = (substr(OA[i], 1, 2) == "s:") ? OL[i] SUBSEP "s" : OL[i] SUBSEP OA[i]
        if (!(key in NF_)) continue
        nf = (NF_[key] == "hub") ? doc : pd "/" NF_[key]
        of = substr(OA[i], 3)
        if (nf != doc || NV[key] != of) print of "\t" nf "\t" NV[key]
      }
    }'
}

# split_relink <file> <origin> <doc> <anchormap> -> the link map for <file> (`old<TAB>new`) on stdout. <origin>
# is where the file's text was written (the doc, for the hub and the parts), which relative links resolve from.
split_relink() {
  local F="$1" O="$2" doc="$3" amap="$4" raw path rest frag dec target hit T nf np new
  while IFS= read -r raw; do
    case "$raw" in http://*|https://*|mailto:*|/*|"") continue ;; esac
    path="${raw%%[#?]*}"; rest="${raw#"$path"}"; frag=""
    case "$rest" in \#*) frag="${rest#\#}" ;; esac
    if [ -z "$path" ]; then
      [ -n "$frag" ] || continue
      target="$O"
    else
      dec="$path"; case "$dec" in *%*) dec="$(url_decode "$dec")" ;; esac
      target="$(normalize_path "$(dirname "$O")/$dec")"
    fi
    new=""
    if [ "$target" = "$doc" ] && [ -n "$frag" ]; then
      case "$frag" in *%*) frag="$(url_decode "$frag")" ;; esac
      hit="$(awk -F'\t' -v f="$frag" '($1 "") == f { print $2 "\t" $3; exit }' "$amap")"
      T="$doc"; nf="$frag"
      [ -z "$hit" ] || IFS=$'\t' read -r T nf <<EOF2
$hit
EOF2
      if [ "$T" = "$F" ]; then np=""; else np="$(relpath "$(dirname "$F")" "$T")"; fi
      new="$np#$nf"
    elif [ "$F" != "$O" ]; then
      [ -n "$path" ] || continue
      new="$(relpath "$(dirname "$F")" "$target")"
      case "$dec" in */) new="$new/" ;; esac
      new="$new$rest"
    else
      continue
    fi
    [ "$new" = "$raw" ] && continue
    printf '%s\t%s\n' "$raw" "$(md_dest "$new")"
  done <<EOF
$(md_link_dests "$F" | csort -u)
EOF
  return 0
}

split_usage() {
  echo "Usage: docs.sh split --outline <doc> | split <doc> --plan <tsv> [--folder-description <text>] [--dry-run] [--skip <path>]… [--also <dir>]… [--rewrite-mentions]" >&2
  return 2
}

# split_outline <doc> -> `line<TAB>level<TAB>subtree<TAB>own<TAB>path`, a header line first; read-only
split_outline() {
  [ -f "$1" ] || { echo "SPLIT: no such doc: $1" >&2; return 1; }
  printf '# line\tlevel\tsubtree chars\town chars\tpath\n'
  split_headings "$1" | awk -F'\t' '{ print $1 "\t" $2 "\t" $5 "\t" $4 "\t" $6 }'
}

cmd_split() {
  local doc="" plan="" fdesc="" dry=0 rewrite=0 skips alsos
  [ "${1:-}" = "--outline" ] && { [ $# -eq 2 ] || { split_usage; return 2; }; split_outline "$2"; return; }
  skips="$(mktemp)"; alsos="$(mktemp)"
  while [ $# -gt 0 ]; do
    case "$1" in
      --plan|--folder-description|--skip|--also)
        [ $# -ge 2 ] || { rm -f "$skips" "$alsos"; split_usage; return 2; }
        case "$1" in
          --plan) plan="$2" ;;
          --folder-description) fdesc="$2" ;;
          --skip) a="${2#./}"; printf '%s\n' "${a%/}" >> "$skips" ;;
          --also) printf '%s\n' "${2%/}" >> "$alsos" ;;
        esac; shift 2 ;;
      --dry-run) dry=1; shift ;;
      --rewrite-mentions) rewrite=1; shift ;;
      -*) echo "SPLIT: unknown option: $1" >&2; rm -f "$skips" "$alsos"; split_usage; return 2 ;;
      *) [ -z "$doc" ] || { rm -f "$skips" "$alsos"; split_usage; return 2; }; doc="${1#./}"; shift ;;
    esac
  done
  [ -n "$doc" ] && [ -n "$plan" ] || { rm -f "$skips" "$alsos"; split_usage; return 2; }
  (
    od="$(mktemp -d)"; lock=""
    trap '[ -z "$lock" ] || rmdir "$lock" 2>/dev/null; rm -rf "$od" "$skips" "$alsos"' EXIT
    case "$doc" in *.md) ;; *) echo "SPLIT: not a markdown doc: $doc" >&2; exit 1 ;; esac
    move_path_ok "$doc" || { echo "SPLIT: the doc must be inside the project: $doc" >&2; exit 1; }
    [ -f "$doc" ] || { echo "SPLIT: no such doc: $doc" >&2; exit 1; }
    [ -f "$plan" ] || { echo "SPLIT: no such plan: $plan" >&2; exit 1; }
    [ "$dry" = 1 ] || { lock="$(project_lock)" || { lock=""; exit 1; }; }
    base="$(basename "$doc" .md)"; dir="$(dirname "$doc")"
    if [ "$dir" = "." ]; then pd="$base"; else pd="$dir/$base"; fi

    split_headings "$doc" > "$od/headings"
    split_resolve "$od/headings" "$plan" > "$od/rows" || { echo "Nothing was split." >&2; exit 1; }
    [ -s "$od/rows" ] || { echo "SPLIT: the plan has no rows" >&2; exit 1; }
    bad=0
    while IFS=$'\t' read -r _ _ _ part _ _; do
      [ -e "$pd/$part.md" ] && { echo "SPLIT: refusing to overwrite: $pd/$part.md" >&2; bad=1; }
    done < "$od/rows"
    if [ ! -d "$pd" ] && { [ -z "$fdesc" ] || [ "$fdesc" = TODO ]; }; then
      echo "SPLIT: $pd/ is a new folder: give its card a description with --folder-description" >&2
      [ "$dry" = 1 ] || bad=1
    fi
    [ "$bad" = 0 ] || { echo "Nothing was split." >&2; exit 1; }

    cp "$doc" "$od/doc"
    split_cut "$doc" "$od/rows" "$od" "$base"
    split_anchor_map "$doc" "$od" "$pd" > "$od/amap"

    if [ "$dry" = 1 ]; then
      while IFS=$'\t' read -r _ _ _ part text _; do
        echo "PART: $pd/$part.md <- $text ($(awk -F'\t' -v f="$part.md" '($1 "") == f && $3 != 0' "$od/prov" | wc -l | tr -d ' ') lines)"
      done < "$od/rows"
      awk -F'\t' -v d="$doc" '{ print "ANCHOR: " d "#" $1 " -> " $2 "#" $3 }' "$od/amap"
      exit 0
    fi

    mkdir -p "$pd"
    if [ ! -f "$pd/_index.md" ]; then
      printf -- '---\ntitle: %s\ndescription: %s\n---\n\n# %s\n' "$base" "$fdesc" "$base" > "$pd/_index.md"
      echo "CREATED: $pd/_index.md"
    fi
    parts="$(mktemp)"
    while IFS=$'\t' read -r _ _ _ part text _; do
      cp "$od/$part.md" "$pd/$part.md"; echo "SPLIT: $pd/$part.md <- $text"
      printf '%s\n' "$pd/$part.md" >> "$parts"
    done < "$od/rows"
    cp "$od/hub" "$od/hub.new"; write_if_changed "$od/hub.new" "$doc" "UPDATED" || true

    # every link into the moved anchors, and the parts' own relative links
    project_files | while IFS= read -r f; do in_skip "$f" "$skips" || printf '%s\n' "$f"; done > "$od/list"
    while IFS= read -r f; do
      case "$f" in *.md) ;; *) continue ;; esac
      o="$f"; { [ "$f" = "$doc" ] || grep -qxF -- "$f" "$parts"; } && o="$doc"
      [ "$o" = "$doc" ] || grep -qF -- "$base.md" "$f" || continue
      split_relink "$f" "$o" "$doc" "$od/amap" > "$od/map"
      [ -s "$od/map" ] && apply_link_map "$f" "$od/map" RELINKED
    done < "$od/list"
    rm -f "$parts"

    # a path with a moved anchor named in other text
    awk -F'\t' -v d="$doc" '{ print d "#" $1 "\t" $2 "#" $3 "\t0" }' "$od/amap" > "$od/ments"
    if [ -s "$od/ments" ]; then
      text_files md < "$od/list" > "$od/tlist"
      if [ "$rewrite" = 1 ]; then rewrite_mentions "$od/ments" "$od/tlist"; else report_mentions "$od/ments" "$od/tlist"; fi
      while IFS= read -r a; do
        [ -d "$a" ] || { echo "SPLIT: --also: no such folder: $a" >&2; continue; }
        find "$a" -type f | csort | text_files md > "$od/tlist"
        report_mentions "$od/ments" "$od/tlist"
      done < "$alsos"
    fi

    [ -f docs/_index.md ] && cmd_index --write docs
    if [ -d docs ]; then out="$(cmd_links docs || true)"; [ -z "$out" ] || printf '%s\n' "$out"; fi
    exit 0
  )
}
