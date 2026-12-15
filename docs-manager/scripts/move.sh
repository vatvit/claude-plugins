#!/usr/bin/env bash
# move.sh — move files inside a project and re-point what names them. Sourced by docs.sh, never
# executed. Relies on lib.sh (and external.sh, for cards) being sourced first.
#
#   docs.sh move <old> <new> [<old> <new>]… [--plan <tsv>] [--skip <dir>]… [--also <dir>]… [--rewrite-mentions]
#
# `onboard` (survey.sh) moves through the same functions: one mover, one link rewriter, one mention
# scanner (PLUG-184).
#
# A moves file is `old<TAB>new`, one file per line, project-relative. A mentions file is
# `old<TAB>new<TAB>isdir`: the moves plus each folder moved as a whole.

# move_file <old> <new> — git mv when the file is tracked, so its history follows it
move_file() {
  mkdir -p "$(dirname "$2")"
  if command -v git >/dev/null 2>&1 && git ls-files --error-unmatch -- "$1" >/dev/null 2>&1; then
    git mv -- "$1" "$2" >/dev/null || return 1
  else
    mv "$1" "$2" || return 1
  fi
  echo "MOVED: $1 -> $2"
  # a folder the move emptied goes too, as it does under git mv
  local d; d="$(dirname "$1")"
  while [ "$d" != "." ] && rmdir "$d" 2>/dev/null; do d="$(dirname "$d")"; done
  return 0
}

# moved_to <movesfile> <path> -> where <path> is now (itself when it did not move). A folder
# is where most of the files moved out of it went, keeping their path below it; a tie leaves it
# where it was, and the link that names it is reported as broken.
moved_to() {
  awk -F'\t' -v p="$2" '
    ($1 "") == p { n = $2 }
    p != "" && index($1, p "/") == 1 {
      r = substr($1, length(p) + 2); k = length($2) - length(r)
      if (k > 1 && substr($2, k) == "/" r) cnt[substr($2, 1, k - 1)]++
    }
    END {
      if (n == "") for (d in cnt) if (cnt[d] > best) { best = cnt[d]; n = d; tie = 0 } else if (cnt[d] == best) tie = 1
      if (tie) n = ""
      print (n == "" ? p : n)
    }' "$1"
}
moved_from() {
  awk -F'\t' -v p="$2" '($2 "") == p { n = $1 } END { print (n == "" ? p : n) }' "$1"
}

# rewrite_links <file> <old-path-of-file> <movesfile>
#
# Every relative link in <file> whose target moved, or that sits in a file that moved, is
# re-pointed at where the target is now. The destinations come from md_link_dests, the one
# link parser; only the destinations it returns are replaced: inside `](…)`, or as the destination
# of a reference definition (`[label]: dest`). Fenced code is left alone, as the parser skips it.
rewrite_links() {
  local file="$1" old="$2" moves="$3" raw path suffix dec target now new map tmp
  map="$(mktemp)"
  while IFS= read -r raw; do
    case "$raw" in http://*|https://*|mailto:*|\#*|/*|"") continue ;; esac
    path="${raw%%[#?]*}"; suffix="${raw#"$path"}"
    [ -n "$path" ] || continue
    dec="$path"; case "$dec" in *%*) dec="$(url_decode "$dec")" ;; esac
    target="$(normalize_path "$(dirname "$old")/$dec")"
    now="$(moved_to "$moves" "$target")"
    [ "$now" != "$target" ] || [ "$file" != "$old" ] || continue
    # a dead link stays as written, so the report names what the author wrote
    [ "$now" != "$target" ] || [ -e "$target" ] || continue
    new="$(relpath "$(dirname "$file")" "$now")"
    case "$dec" in */) new="$new/" ;; esac
    [ "$new" = "$dec" ] && continue
    printf '%s\t%s\n' "$raw" "$(md_dest "$new$suffix")" >> "$map"
  done <<EOF
$(md_link_dests "$file" | csort -u)
EOF
  [ -s "$map" ] && apply_link_map "$file" "$map" RELINKED
  rm -f "$map"
}

# apply_link_map <file> <mapfile> <label> — replace link destinations in <file>: each map line is
# `old<TAB>new`, both as written in a link. Only a whole destination inside `](…)` (bare or `<…>`) or a
# reference definition's destination is replaced; fenced code is left alone. Diff-guarded, `<label>: <file>`
# when it wrote. rewrite_links and split build the maps; this is the one writer of links.
apply_link_map() {
  local tmp
  tmp="$(mktemp)"
  awk -v mapf="$2" "$AWK_FENCE$AWK_REFDEF"'
    BEGIN { while ((getline l < mapf) > 0) { t = index(l, "\t"); from[++n] = substr(l, 1, t - 1); to[n] = substr(l, t + 1) } }
    in_fence($0) { print; next }
    # a reference definition: replace its destination span, `<…>` included
    (d = refdef_dest($0)) != "" {
      s = $0
      for (k = 1; k <= n; k++) if (d == from[k]) { s = substr(s, 1, RD_AT - 1) to[k] substr(s, RD_AT + RD_LEN); break }
      print s; next
    }
    # replace `](raw` (bare, ending at ")" or blank) and `](<raw>`, scanning left to right
    {
      s = $0; out = ""
      while ((i = index(s, "](")) > 0) {
        out = out substr(s, 1, i + 1); s = substr(s, i + 2)
        ws = s; sub(/[^ \t].*$/, "", ws); out = out ws; s = substr(s, length(ws) + 1)
        for (k = 1; k <= n; k++) {
          if (substr(s, 1, length(from[k]) + 2) == "<" from[k] ">") { out = out to[k]; s = substr(s, length(from[k]) + 3); break }
          nx = substr(s, length(from[k]) + 1, 1)
          if (substr(s, 1, length(from[k])) == from[k] && (nx == ")" || nx == " " || nx == "\t")) {
            out = out to[k]; s = substr(s, length(from[k]) + 1); break
          }
        }
      }
      print out s
    }' "$1" > "$tmp"
  write_if_changed "$tmp" "$1" "$3" || true
}

# text_files [md] — filter a list of paths (stdin) to text files: binary and office extensions are
# dropped, and markdown too unless the argument is `md`.
text_files() {
  awk -v exts="$EXTERNAL_EXTS" -v md="${1:-}" '
    BEGIN { n = split(exts " png jpg jpeg gif webp ico bmp zip gz tgz tar jar woff woff2 ttf otf eot mp3 mp4 mov", x, " ")
            for (i = 1; i <= n; i++) skip[x[i]] = 1
            if (md != "md") { skip["md"] = 1; skip["markdown"] = 1 } }
    { e = $0; sub(/^.*\//, "", e); if (!index(e, ".")) { print; next } sub(/^.*\./, "", e); if (!(tolower(e) in skip)) print }'
}

# AWK_MENTION — awk `mention_sub(line)`: <line> with every *bounded* mention of an old path replaced by
# its new path, and MHIT set to the indexes of the pairs it found. Pairs come from MFROM/MTO/MDIR[1..MN].
# Bounded: the character before is no path character (letter, digit, `_ - . /`), and the one after is none
# either, or a `.` that ends a sentence; `/` after is allowed for a folder moved whole. So `mydocs/a.md`,
# `docs/a.mdx` and `docs/a.md.bak` are not mentions of `docs/a.md`. The longest old path wins, and every
# pair is matched against the original line at once, so `a -> b` and `b -> c` in one batch cannot chain.
# Runs under LC_ALL=C: the walk is byte-wise.
AWK_MENTION='
function pathc(c) { return c != "" && index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-./", c) > 0 }
function mention_sub(line,   out, i, k, best, bl, L, b, a, a2, any) {
  MHIT = ""; any = 0
  for (k = 1; k <= MN; k++) if (index(line, MFROM[k])) { any = 1; break }
  if (!any) return line
  out = ""; i = 1; L = length(line)
  while (i <= L) {
    best = 0; bl = 0
    for (k = 1; k <= MN; k++) {
      if (length(MFROM[k]) <= bl || substr(line, i, length(MFROM[k])) != MFROM[k]) continue
      b = (i > 1) ? substr(line, i - 1, 1) : ""
      a = substr(line, i + length(MFROM[k]), 1); a2 = substr(line, i + length(MFROM[k]) + 1, 1)
      if (pathc(b)) continue
      if (a == "/" ? !MDIR[k] : (pathc(a) && !(a == "." && !pathc(a2)))) continue
      best = k; bl = length(MFROM[k])
    }
    if (best) { out = out MTO[best]; if (!index(" " MHIT, " " best " ")) MHIT = MHIT best " "; i += bl }
    else { out = out substr(line, i, 1); i++ }
  }
  return out
}
function mention_load(f,   l, p) {
  while ((getline l < f) > 0) { split(l, p, "\t"); MFROM[++MN] = p[1]; MTO[MN] = p[2]; MDIR[MN] = (p[3] == "1") }
  close(f)
}'

# report_mentions <mentionsfile> <listfile> — a `REVIEW: <file>:<line> names <old>, now <new>` line for
# each bounded mention of an old path in the files listed. Never writes.
report_mentions() {
  LC_ALL=C awk -v mf="$1" -v listf="$2" "$AWK_MENTION"'
    BEGIN {
      mention_load(mf)
      while ((getline f < listf) > 0) {
        nr = 0
        while ((getline line < f) > 0) {
          nr++; mention_sub(line)
          c = split(MHIT, h, " ")
          for (j = 1; j <= c; j++) printf "REVIEW: %s:%d names %s, now %s\n", f, nr, MFROM[h[j]], MTO[h[j]]
        }
        close(f)
      }
    }'
}

# rewrite_mentions <mentionsfile> <listfile> — rewrite every bounded mention in the files listed,
# diff-guarded, one `REWROTE: <file>` per file changed.
rewrite_mentions() {
  local f tmp
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    tmp="$(mktemp)"
    LC_ALL=C awk -v mf="$1" "$AWK_MENTION"'BEGIN { mention_load(mf) } { print mention_sub($0) }' "$f" > "$tmp"
    write_if_changed "$tmp" "$f" "REWROTE" || true
  done < "$2"
}

# move_path_ok <path> -> 0 when <path> is a plain project-relative path: not empty, not absolute, no `..`
move_path_ok() {
  case "$1" in ''|/*) return 1 ;; esac
  case "/$1/" in */../*) return 1 ;; esac
  return 0
}

# move_plan <pairsfile> <movesfile> <mentionsfile> -> expand folders into their files, add each external
# file's card, and check the whole batch before anything moves. Reports every problem; non-zero if any.
move_plan() {
  local rc=0 s d f rel
  : > "$2"; : > "$3"
  while IFS=$'\t' read -r s d; do
    s="${s#./}"; s="${s%/}"; d="${d#./}"; d="${d%/}"
    move_path_ok "$s" && move_path_ok "$d" || { echo "MOVE: both paths must be inside the project: $s -> $d" >&2; rc=1; continue; }
    if [ -d "$s" ]; then
      printf '%s\t%s\t1\n' "$s" "$d" >> "$3"
      while IFS= read -r f; do
        [ -n "$f" ] || continue
        rel="${f#"$s"/}"; printf '%s\t%s\n' "$f" "$d/$rel" >> "$2"
      done <<EOF
$(find "$s" -type f | csort)
EOF
    elif [ -f "$s" ]; then
      printf '%s\t%s\n' "$s" "$d" >> "$2"
    else
      echo "MOVE: no such file: $s" >&2; rc=1
    fi
  done < "$1"
  # an external file takes its card along, unless the batch already moves the card
  while IFS=$'\t' read -r s d; do
    is_external_name "$s" && [ -f "$s.md" ] || continue
    awk -F'\t' -v c="$s.md" '($1 "") == c { f = 1 } END { exit !f }' "$2" || printf '%s\t%s\n' "$s.md" "$d.md" >> "$2"
  done <<EOF
$(cat "$2")
EOF
  awk -F'\t' '{ s[$1]++; d[$2]++ }
    END { for (k in s) if (s[k] > 1) printf "MOVE: %s is moved twice\n", k
          for (k in d) if (d[k] > 1) printf "MOVE: two files move to %s\n", k }' "$2" | csort >&2
  awk -F'\t' '{ s[$1]++; d[$2]++ } END { for (k in s) if (s[k] > 1) bad = 1; for (k in d) if (d[k] > 1) bad = 1; exit bad }' "$2" || rc=1
  while IFS=$'\t' read -r s d; do
    [ -n "$d" ] && [ -e "$d" ] && { echo "MOVE: refusing to overwrite: $d" >&2; rc=1; }
  done < "$2"
  awk -F'\t' '{ print $1 "\t" $2 "\t0" }' "$2" >> "$3"
  return $rc
}

# project_lock -> take the project's move lock (`mkdir`, in the git common dir, else in the project) and print
# its path; non-zero, with the reason on stderr, when another move or split holds it. The caller removes it.
project_lock() {
  local lock=".docs-manager-move.lock" g
  if command -v git >/dev/null 2>&1 && g="$(git rev-parse --git-common-dir 2>/dev/null)"; then lock="$g/docs-manager-move.lock"; fi
  mkdir "$lock" 2>/dev/null || { echo "MOVE: another move is running in this project ($lock); if none is, remove that folder" >&2; return 1; }
  printf '%s\n' "$lock"
}

# in_skip <path> <skipfile> -> 0 when <path> is one of the skipped folders or under one
in_skip() {
  awk -v p="$1" '{ if (p == $0 || index(p, $0 "/") == 1) f = 1 } END { exit !f }' "$2"
}

move_usage() {
  echo "Usage: docs.sh move <old> <new> [<old> <new>]… [--plan <tsv>] [--skip <dir>]… [--also <dir>]… [--rewrite-mentions]" >&2
  return 2
}

# cmd_move — run from the project root; every path is project-relative.
cmd_move() {
  local pairs skips alsos rewrite=0 a b
  pairs="$(mktemp)"; skips="$(mktemp)"; alsos="$(mktemp)"
  while [ $# -gt 0 ]; do
    case "$1" in
      --plan) [ $# -ge 2 ] || { rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2; }
              [ -f "$2" ] || { echo "MOVE: no such plan: $2" >&2; rm -f "$pairs" "$skips" "$alsos"; return 1; }
              awk -F'\t' 'NF >= 2 && $1 !~ /^#/ { print $1 "\t" $2 }' "$2" >> "$pairs"; shift 2 ;;
      --skip) [ $# -ge 2 ] || { rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2; }
              a="${2#./}"; printf '%s\n' "${a%/}" >> "$skips"; shift 2 ;;
      --also) [ $# -ge 2 ] || { rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2; }
              printf '%s\n' "${2%/}" >> "$alsos"; shift 2 ;;
      --rewrite-mentions) rewrite=1; shift ;;
      -*) echo "MOVE: unknown option: $1" >&2; rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2 ;;
      *)  [ $# -ge 2 ] || { rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2; }
          case "$2" in -*) rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2 ;; esac
          printf '%s\t%s\n' "$1" "$2" >> "$pairs"; shift 2 ;;
    esac
  done
  [ -s "$pairs" ] || { rm -f "$pairs" "$skips" "$alsos"; move_usage; return 2; }
  (
    lock="$(project_lock)" || exit 1
    moves="$(mktemp)"; ments="$(mktemp)"; list="$(mktemp)"
    trap 'rmdir "$lock" 2>/dev/null; rm -f "$moves" "$ments" "$list" "$pairs" "$skips" "$alsos"' EXIT
    move_plan "$pairs" "$moves" "$ments" || { echo "Nothing was moved." >&2; exit 1; }

    while IFS=$'\t' read -r a b; do
      [ -n "$a" ] && { move_file "$a" "$b" || exit 1; }
    done < "$moves"

    project_files | while IFS= read -r f; do in_skip "$f" "$skips" || printf '%s\n' "$f"; done > "$list"
    while IFS= read -r f; do
      case "$f" in *.md) rewrite_links "$f" "$(moved_from "$moves" "$f")" "$moves" ;; esac
    done < "$list"

    text_files md < "$list" > "$list.t"; mv "$list.t" "$list"
    if [ "$rewrite" = 1 ]; then rewrite_mentions "$ments" "$list"; else report_mentions "$ments" "$list"; fi
    # outside the project (agent memory): reported, never written
    while IFS= read -r a; do
      [ -d "$a" ] || { echo "MOVE: --also: no such folder: $a" >&2; continue; }
      find "$a" -type f | csort | text_files md > "$list"
      report_mentions "$ments" "$list"
    done < "$alsos"

    [ -f docs/_index.md ] && cmd_index --write docs
    if [ -d docs ]; then out="$(cmd_links docs || true)"; [ -z "$out" ] || printf '%s\n' "$out"; fi
    exit 0
  )
}
