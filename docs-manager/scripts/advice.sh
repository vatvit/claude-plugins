#!/usr/bin/env bash
# advice.sh — advice on how the docs set is organised (PLUG-180). Sourced by docs.sh, never executed.
#
# A doc too large or with too many `##` sections, a folder with too many entries, a description that does
# not say which doc to open: each is a **finding** with its measure, its threshold and what to do. Advice
# never fails anything — `docs.sh advice` exits 0, and `check` prints one summary line.
#
# Thresholds live in the folder cards (`_index.md` frontmatter), inherited down the tree key by key
# (`folder_card_chain`); `advice: off` excuses a folder with everything under it, or a single doc in its own
# frontmatter. A threshold of 0 turns its metric off.
#
# Shape: every metric is one function emitting records `<path>\t<metric>\t<line>`; `advice_records` sorts
# them. A new metric is a new function and one call, never a branch in the printer.

# key → default. The order is the order findings about settings are reported in.
ADVICE_DEFAULTS='advice-doc-chars	15000
advice-doc-sections	8
advice-folder-files	20
advice-desc-words	4
advice-desc-chars	200
advice-verify	off
advice	on'

# advice_settings <dir> <root> -> `set<TAB>key<TAB>value` for every advice key, resolved for <dir>, and
# `bad<TAB>card<TAB>key<TAB>value` for a value that is not accepted (the inherited one is used instead).
advice_settings() {
  local defaults; defaults="$(mktemp)"
  printf '%s\n' "$ADVICE_DEFAULTS" > "$defaults"
  folder_card_chain "$1" "$2" | awk -F'\t' -v defaults="$defaults" '
    BEGIN { while ((getline l < defaults) > 0) { split(l, kv, "\t"); n++; key[n] = kv[1]; def[kv[1]] = kv[2] } }
    !($2 in def) || ($2 in val) { next }
    $2 == "advice" && ($3 == "on" || $3 == "off") { val[$2] = $3; next }
    $2 == "advice-verify" && ($3 == "human" || $3 == "off") { val[$2] = $3; next }
    $2 != "advice" && $2 != "advice-verify" && $3 ~ /^[0-9]+$/ { val[$2] = $3 + 0; next }
    { print "bad\t" $1 "\t" $2 "\t" $3 }
    END { for (i = 1; i <= n; i++) print "set\t" key[i] "\t" (key[i] in val ? val[key[i]] : def[key[i]]) }'
  rm -f "$defaults"
}

# doc_measure <file> -> `total<TAB>chars<TAB>sections`, then `sec<TAB>chars<TAB>heading` per `##` section.
# Characters count the whole file as read (frontmatter, fences, generated blocks); a `##` inside a code
# fence is text, not a heading.
doc_measure() {
  LC_ALL=C awk "$AWK_FENCE$AWK_CHARS"'
    { c = chars($0) + 1; total += c }
    !in_fence($0) && /^ *## / {
      h = $0; sub(/^ *## +/, "", h); sub(/[ \t]+#+[ \t]*$/, "", h); sub(/[ \t]+$/, "", h)
      cur = ++ns; head[ns] = h
    }
    { if (cur) size[cur] += c }
    END {
      print "total\t" total + 0 "\t" ns + 0
      for (i = 1; i <= ns; i++) print "sec\t" size[i] "\t" head[i]
    }' "$1"
}

# advice_doc <doc> <max-chars> <max-sections> -> findings for one doc's size and sections
advice_doc() {
  doc_measure "$1" | awk -F'\t' -v f="$1" -v mc="$2" -v ms="$3" '
    $1 == "total" { total = $2; ns = $3; next }
    { n++; sz[n] = $2; hd[n] = $3 }
    END {
      if (mc > 0 && total > mc) {
        for (i = 1; i <= n; i++) ord[i] = i
        for (i = 2; i <= n; i++) for (j = i; j > 1 && sz[ord[j]] > sz[ord[j-1]]; j--) { t = ord[j]; ord[j] = ord[j-1]; ord[j-1] = t }
        top = ""
        for (i = 1; i <= n && i <= 3; i++) top = top (i > 1 ? ", " : "") "\"" hd[ord[i]] "\" " sz[ord[i]]
        msg = n ? "split it into docs of their own; largest sections: " top : "split it into docs of their own; it has no ## sections to split by, add them first"
        printf "%s\tdoc-chars\tADVICE doc-chars: %s: %d > %d — %s\n", f, f, total, mc, msg
      }
      if (ms > 0 && ns > ms) {
        names = ""
        for (i = 1; i <= n && i <= 12; i++) names = names (i > 1 ? ", " : "") hd[i]
        if (n > 12) names = names ", …"
        printf "%s\tdoc-sections\tADVICE doc-sections: %s: %d > %d — one purpose per doc; its sections: %s\n", f, f, ns, ms, names
      }
    }'
}

# advice_folder_files <dir> <entries-file> <max> -> a finding when the folder lists more than <max> entries
# (sub-folders not counted), with the groups of 3+ names sharing a first word as candidate sub-folders
advice_folder_files() {
  [ "$3" -gt 0 ] || return 0
  awk -F'\t' -v d="${1%/}/" -v max="$3" '
    $1 == "sub" { next }
    { n++; w = $3; sub(/[-_.].*$/, "", w); if (!(w in cnt)) order[++nw] = w; cnt[w]++ }
    END {
      if (n <= max) exit
      g = ""
      for (i = 1; i <= nw; i++) if (cnt[order[i]] >= 3) g = g (g == "" ? "" : ", ") order[i] "-* (" cnt[order[i]] ")"
      msg = g == "" ? "group into sub-folders by what their descriptions say" : "group into sub-folders: " g
      printf "%s\tfolder-files\tADVICE folder-files: %s: %d > %d — %s\n", d, d, n, max, msg
    }' "$2"
}

# advice_descriptions <descs-file> <min-words> <max-chars> -> findings for the descriptions a folder's index
# shows; <descs-file> holds `desc-file<TAB>description` lines
advice_descriptions() {
  LC_ALL=C awk -F'\t' -v minw="$2" -v maxc="$3" "$AWK_CHARS"'
    { n++; f[n] = $1; d[n] = $2; if ($2 != "") seen[$2] = seen[$2] ? seen[$2] "\t" $1 : $1 }
    function out(file, text) { printf "%s\tdesc\tADVICE desc: %s: %s\n", file, file, text }
    END {
      for (i = 1; i <= n; i++) {
        if (d[i] == "") { out(f[i], "missing — say in one line what it holds"); continue }
        if (d[i] == "TODO") { out(f[i], "TODO — say in one line what it holds"); continue }
        w = split(d[i], tmp, /[ \t]+/)
        if (minw > 0 && w < minw) out(f[i], w " words < " minw " — say what it holds, not only its name")
        c = chars(d[i])
        if (maxc > 0 && c > maxc) out(f[i], c " chars > " maxc " — one line for the index; move the detail into the doc")
        k = split(seen[d[i]], others, "\t")
        for (j = 1; j <= k; j++) if (others[j] != f[i]) out(f[i], "same as " others[j] " — say how they differ")
      }
    }' "$1"
}

# advice_records <root> -> every finding as `<path><TAB><metric><TAB><line>`, then `excused<TAB><folders><TAB><docs>`
advice_records() {
  local root="${1%/}" dir tmp entries descs kind a b c path label href descf own n_dirs=0 n_docs=0
  local doc_chars doc_sections folder_files desc_words desc_chars on verify own_verify
  tmp="$(mktemp)"; entries="$(mktemp)"; descs="$(mktemp)"
  while IFS= read -r dir; do
    [ -n "$dir" ] || continue
    advice_settings "$dir" "$root" > "$tmp"
    while IFS=$'\t' read -r kind a b c; do   # set key value | bad card key value
      if [ "$kind" = bad ]; then
        printf '%s\tSETTING\tADVICE SETTING: %s: %s: %s — not accepted; the inherited value is used\n' "$a" "$a" "$b" "$c"
        continue
      fi
      case "$a" in
        advice-doc-chars) doc_chars="$b" ;; advice-doc-sections) doc_sections="$b" ;;
        advice-folder-files) folder_files="$b" ;; advice-desc-words) desc_words="$b" ;;
        advice-desc-chars) desc_chars="$b" ;; advice) on="$b" ;;
        advice-verify) verify="$b" ;;
      esac
    done < "$tmp"
    [ "$(fm_field "$dir/_index.md" advice)" = off ] && n_dirs=$((n_dirs + 1))

    list_entries "$dir" > "$entries"; : > "$descs"
    while IFS=$'\t' read -r kind path label href descf; do
      [ "$kind" = ext-nocard ] && continue   # `external check` already reports a file with no card
      own=""; [ "$kind" = doc ] && own="$(fm_field "$path" advice)"
      [ "$own" = off ] && { n_docs=$((n_docs + 1)); continue; }
      if [ "$kind" = doc ] && { [ "$on" = on ] || [ "$own" = on ]; }; then
        advice_doc "$path" "$doc_chars" "$doc_sections"
        own_verify="$(fm_field "$path" advice-verify)"
        case "$own_verify" in human|off) ;; *) own_verify="$verify" ;; esac
        advice_verify "$path" "$own_verify"
      fi
      [ "$on" = on ] && [ "$descf" != - ] && printf '%s\t%s\n' "$descf" "$(fm_field "$descf" description)" >> "$descs"
    done < "$entries"
    if [ "$on" = on ]; then
      advice_folder_files "$dir" "$entries" "$folder_files"
      advice_descriptions "$descs" "$desc_words" "$desc_chars"
    fi
  done <<EOF
$(docs_dirs "$root")
EOF
  rm -f "$tmp" "$entries" "$descs"
  printf 'excused\t%s\t%s\n' "$n_dirs" "$n_docs"
}

# advice_lines <root> -> the findings sorted by path then metric, each once, then the excused line if any
advice_lines() {
  local records excused
  records="$(advice_records "$1")"
  excused="$(printf '%s\n' "$records" | awk -F'\t' '$1 == "excused" && ($2 + $3) > 0 { print "excused: " $2 " folders, " $3 " docs" }')"
  printf '%s\n' "$records" | awk -F'\t' '$1 != "excused"' | csort -t "$(printf '\t')" -k1,1 -k2,2 -k3 -u | cut -f3-
  [ -z "$excused" ] || printf '%s\n' "$excused"
  return 0
}

# cmd_advice [root] — print every finding; exit 0 whatever it finds, 1 only for a missing root
cmd_advice() {
  local root="${1:-$ROOT_DEFAULT}"
  [ -d "$root" ] || { echo "No such root: $root" >&2; return 1; }
  advice_lines "$root"
}

# advice_summary <root> — for `check`: one line when there are findings, one when anything is excused,
# nothing otherwise, so a clean tree's `check` output is unchanged. Never fails.
advice_summary() {
  local lines n
  lines="$(advice_lines "$1")"
  n="$(printf '%s\n' "$lines" | grep -c '^ADVICE' || true)"
  [ "$n" -eq 0 ] || echo "advice: $n findings (run: docs.sh advice)"
  printf '%s\n' "$lines" | grep '^excused:' || true
  return 0
}
