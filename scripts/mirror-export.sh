#!/usr/bin/env bash
# mirror-export.sh — publish this repo into a mirror repo under another identity, as one snapshot commit
# (docs/mirror.md, PLUG-196). The user runs it; it never pushes.
#
#   mirror-export.sh export <mirror-dir> [--adopt]   write the snapshot and commit it in the mirror
#   mirror-export.sh status <mirror-dir>             how many source commits the mirror is behind
#
# --adopt: on a collision with a file only the mirror has, take it over instead of refusing.
# The source is the repo this script is committed in, at HEAD; the mirror's path is never stored.
set -euo pipefail

die() { echo "mirror-export: $*" >&2; exit 2; }
csort() { LC_ALL=C sort "$@"; }
SRC="$(git -C "$(cd "$(dirname "$0")" && pwd -P)" rev-parse --show-toplevel)"
SRC_CONF="$SRC/scripts/mirror.conf"
LEAKS="$SRC/scripts/check-push-leaks.sh"

# conf <file> id|exclude — "key<TAB>value" per id.<key>= line, or the value per exclude= line
conf() {
    awk -v want="$2" '
        /^[[:space:]]*(#|$)/ { next }
        { i = index($0, "="); if (!i) next; k = substr($0, 1, i - 1); v = substr($0, i + 1)
          if (want == "id" && substr(k, 1, 3) == "id.") print substr(k, 4) "\t" v
          else if (want == "exclude" && (k "") == "exclude") print v }' "$1"
}

# excluded — paths on stdin, the ones under no exclude= line (file $W/excl) on stdout
not_excluded() {
    awk -v ex="$W/excl" '
        BEGIN { while ((getline e < ex) > 0) if (e != "") E[++n] = e }
        { for (i = 1; i <= n; i++) {
              e = E[i]
              if ($0 == e || (substr(e, length(e)) == "/" && substr($0, 1, length(e)) == e)) next
              if (substr(e, length(e)) != "/" && substr($0, 1, length(e) + 1) == e "/") next }
          print }'
}

# pathspec — the exclude list as git pathspecs, one per line, for rev-list / log
pathspecs() { printf '.\n'; awk '{ sub(/\/$/, ""); print ":(exclude)" $0 }' "$W/excl"; }
range_log() {   # range_log <format> <old> <new> — commits in old..new touching an exported path
    local f="$1" r="$2..$3" p
    set --; while IFS= read -r p; do set -- "$@" "$p"; done <<EOF
$(pathspecs)
EOF
    git -C "$SRC" log --format="$f" "$r" -- "$@"
}

# load <mirror> — $W/pairs (src<TAB>dst, longest src first), $W/tokpat (gate patterns), $W/excl
load() {
    conf "$SRC_CONF" id > "$W/src-id"; conf "$1/.mirror/conf" id > "$W/dst-id"
    [ -s "$W/src-id" ] || die "no id. lines in scripts/mirror.conf"
    awk -F'\t' 'FNR == NR { D[$1 ""] = $2; has[$1 ""] = 1; next }
        { if (!has[$1 ""]) { print "missing\t" $1; next }
          if ($2 == "") { print "empty\t" $1; next }
          print length($2) "\t" $2 "\t" D[$1 ""] }' "$W/dst-id" "$W/src-id" > "$W/joined"
    if grep -q '^missing	' "$W/joined"; then die ".mirror/conf has no value for: $(awk -F'\t' '$1 == "missing" { printf "%s id.%s", s, $2; s = "," }' "$W/joined")"; fi
    grep -q '^empty	' "$W/joined" && die "scripts/mirror.conf has an empty id. value"
    csort -t "$(printf '\t')" -k1,1nr "$W/joined" | cut -f2,3 > "$W/pairs"
    # a source name as a word-bounded ERE, metacharacters escaped by a character loop
    cut -f1 "$W/pairs" | awk '{ o = ""; for (i = 1; i <= length($0); i++) { c = substr($0, i, 1)
            o = o (index("\\.[]()*+?{}|^$", c) ? "\\" c : c) }
        print "(^|[^A-Za-z0-9])" o "([^A-Za-z0-9]|$)" }' > "$W/tokpat"
    { conf "$SRC_CONF" exclude; conf "$1/.mirror/conf" exclude; } | csort -u > "$W/excl"
}

# replace <files…> — every source name, as a whole word, becomes the mirror's; bytes otherwise kept
replace() {
    LC_ALL=C awk -v pairs="$W/pairs" '
        function w(c) { return c ~ /[A-Za-z0-9]/ }
        BEGIN { FS = "\t"; while ((getline l < pairs) > 0) { split(l, a, "\t"); S[++n] = a[1]; D[n] = a[2] }
                RS = "\001"; ORS = "" }
        { s = $0; out = ""; pos = 1; L = length(s)
          while (pos <= L) {
              best = 0; bk = 0; rest = substr(s, pos)
              for (k = 1; k <= n; k++) { p = index(rest, S[k]); if (p && (!best || p < best)) { best = p; bk = k } }
              if (!best) { out = out rest; break }
              at = pos + best - 1; l = length(S[bk])
              out = out substr(s, pos, best - 1)
              if ((at == 1 || !w(substr(s, at - 1, 1))) && !w(substr(s, at + l, 1))) { out = out D[bk]; pos = at + l }
              else { out = out substr(s, at, 1); pos = at + 1 }
          }
          printf "%s", out > (FILENAME ".mx"); close(FILENAME ".mx") }' "$@"
    local f
    for f in "$@"; do
        if [ -f "$f.mx" ]; then cat "$f.mx" > "$f"; rm -f "$f.mx"; fi   # cat > keeps the exec bit
    done
}

# hashes <dir> — "<hash>\t<x|->\t<path>" per path on stdin; an _index.md is hashed without its AUTO-INDEX block
hashes() {
    local d="$1" f h
    while IFS= read -r f; do
        if [ ! -e "$d/$f" ]; then printf -- '-\t-\t%s\n' "$f"; continue; fi
        case "$f" in
            _index.md|*/_index.md) h="$(awk '/AUTO-INDEX:START/ { skip = 1 } !skip { print } /AUTO-INDEX:END/ { skip = 0 }' "$d/$f" | git hash-object --stdin)" ;;
            *) h="$(git hash-object "$d/$f")" ;;
        esac
        printf '%s\t%s\t%s\n' "$h" "$( [ -x "$d/$f" ] && echo x || echo -)" "$f"
    done
}

# overlay <marketplace.json> <overlay> — the overlay's plugin objects appended to the plugins list
overlay() {
    awk -v ov="$2" '
        { L[++n] = $0; if ($0 == "  ]") { c++; at = n } }
        END {
            if (c != 1) { print "marketplace.json: expected one plugins list closing on its own line \"  ]\"" > "/dev/stderr"; exit 1 }
            for (i = 1; i < at; i++) { last = i; if (L[i] ~ /[^[:space:]]/) lastc = i }
            for (i = 1; i < at; i++) print L[i] (i == lastc ? "," : "")
            while ((getline o < ov) > 0) O[++m] = o
            while (m > 0 && O[m] !~ /[^[:space:]]/) m--
            for (i = 1; i <= m; i++) print O[i]
            for (i = at; i <= n; i++) print L[i]
        }' "$1" > "$1.ov" && cat "$1.ov" > "$1" && rm -f "$1.ov"
}

mirror_dir() {
    [ -n "${1:-}" ] && [ -d "$1" ] || die "no such mirror folder: ${1:-}"
    M="$(cd "$1" && pwd -P)"
    [ "$(git -C "$M" rev-parse --show-toplevel 2>/dev/null)" = "$M" ] || die "$M is not the top of a git repo"
    [ "$M" != "$SRC" ] || die "the mirror is this repo"
    [ -f "$M/.mirror/conf" ] || die "$M has no .mirror/conf (docs/mirror.md says what it holds)"
}

cmd_status() {
    local old n
    mirror_dir "$1"; W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT; load "$M"
    old="$(cat "$M/.mirror/upstream" 2>/dev/null || true)"
    [ -n "$old" ] || { echo "never exported"; return 0; }
    git -C "$SRC" cat-file -e "$old^{commit}" 2>/dev/null || die "the recorded upstream $old is not in this repo"
    n="$(range_log '%h' "$old" HEAD | awk 'END { print NR }')"
    echo "behind: $n source commit(s) since ${old:0:12}"
}

cmd_export() {
    local adopt=0 old new n f bad
    mirror_dir "$1"; shift
    while [ $# -gt 0 ]; do case "$1" in --adopt) adopt=1; shift ;; *) die "unknown argument: $1" ;; esac; done
    [ -z "$(git -C "$M" status --porcelain)" ] || die "the mirror has uncommitted changes; commit or drop them first"
    W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT; load "$M"
    new="$(git -C "$SRC" rev-parse HEAD)"
    old="$(cat "$M/.mirror/upstream" 2>/dev/null || true)"
    if [ -n "$old" ]; then
        git -C "$SRC" cat-file -e "$old^{commit}" 2>/dev/null || die "the recorded upstream $old is not in this repo"
        n="$(range_log '%h' "$old" "$new" | awk 'END { print NR }')"
        [ "$n" -gt 0 ] || { echo "up to date (upstream ${old:0:12})"; return 0; }
    fi

    # the snapshot: the committed tree, excluded paths dropped, names replaced
    mkdir "$W/t"; git -C "$SRC" archive HEAD | tar -x -C "$W/t"
    git -C "$SRC" ls-tree -r --name-only HEAD | not_excluded | csort > "$W/files"
    cut -f1 "$W/pairs" > "$W/names"   # text files (git's own binary test) holding a source name
    { git -C "$SRC" grep -I -l -F -f "$W/names" HEAD || true; } | sed 's/^HEAD://' | not_excluded > "$W/text"
    if [ -s "$W/text" ]; then
        set --; while IFS= read -r f; do set -- "$@" "$W/t/$f"; done < "$W/text"; replace "$@"
    fi
    [ ! -f "$M/.mirror/marketplace-overlay.json" ] || [ ! -f "$W/t/.claude-plugin/marketplace.json" ] \
        || overlay "$W/t/.claude-plugin/marketplace.json" "$M/.mirror/marketplace-overlay.json"

    # what the mirror changed since the last export, and what only the mirror has
    touch "$W/owned"; [ ! -f "$M/.mirror/manifest" ] || cut -f3 "$M/.mirror/manifest" | csort > "$W/owned"
    if [ -s "$W/owned" ]; then
        hashes "$M" < "$W/owned" > "$W/now"
        bad="$(awk -F'\t' 'FNR == NR { R[$3 ""] = $1 "\t" $2; next } (R[$3 ""] "") != ($1 "\t" $2) { print "  " $3 }' "$M/.mirror/manifest" "$W/now")"
        [ -z "$bad" ] || die "changed in the mirror since the last export (fix it in the source, or undo it in the mirror):
$bad"
    fi
    bad=""
    while IFS= read -r f; do
        [ -n "$f" ] && [ -e "$M/$f" ] || continue
        cmp -s "$M/$f" "$W/t/$f" && continue
        bad="$bad
  $f"
    done <<EOF
$(LC_ALL=C comm -23 "$W/files" "$W/owned")
EOF
    [ -z "$bad" ] || [ "$adopt" = 1 ] || die "these exported files exist only in the mirror (move them, or run with --adopt to let the export own them):$bad"

    # write: drop what the source no longer has, copy the rest, regenerate the doc indexes
    while IFS= read -r f; do [ -z "$f" ] || rm -f "$M/$f"; done <<EOF
$(LC_ALL=C comm -13 "$W/files" "$W/owned")
EOF
    while IFS= read -r f; do
        mkdir -p "$(dirname "$M/$f")"
        cmp -s "$W/t/$f" "$M/$f" 2>/dev/null || cat "$W/t/$f" > "$M/$f"
        if [ -x "$W/t/$f" ]; then chmod +x "$M/$f"; else chmod -x "$M/$f"; fi
    done < "$W/files"
    if [ -f "$M/docs-manager/scripts/docs.sh" ] && [ -d "$M/docs" ]; then
        (cd "$M" && bash docs-manager/scripts/docs.sh index --write > /dev/null) || { restore; die "docs index failed in the mirror; nothing committed"; }
    fi
    hashes "$M" < "$W/files" > "$M/.mirror/manifest"
    printf '%s\n' "$new" > "$M/.mirror/upstream"

    # the message: what changed upstream, names replaced, and where it came from
    if [ -n "$old" ]; then
        { echo "Sync from upstream: $n change(s)"; echo; range_log '- %s' "$old" "$new"; echo; echo "Upstream: ${old:0:12}..${new:0:12}"; } > "$W/msg"
    else
        { echo "Snapshot from upstream"; echo; echo "Upstream: ${new:0:12}"; } > "$W/msg"
    fi
    replace "$W/msg"

    git -C "$M" add -A
    if [ -z "$(git -C "$M" status --porcelain)" ]; then echo "up to date"; return 0; fi
    if ! (cd "$M" && bash "$LEAKS" staged --also "$W/tokpat" --message "$W/msg"); then
        restore; die "leak gate: a source name is left in the export (above); nothing committed, the mirror is as it was"
    fi
    git -C "$M" commit -q -F "$W/msg"
    echo "exported: $(git -C "$M" diff --name-only HEAD~1 HEAD 2>/dev/null | awk 'END { print NR }') file(s) changed, commit $(git -C "$M" rev-parse --short HEAD) (not pushed)"
}

# restore — the mirror as it was: it was clean before the export wrote anything
restore() { git -C "$M" reset -q --hard HEAD; git -C "$M" clean -fdq; }

case "${1:-}" in
    export) shift; cmd_export "$@" ;;
    status) shift; cmd_status "$@" ;;
    -h|--help) sed -n '2,9p' "$0" ;;
    *) die "usage: mirror-export.sh export <mirror-dir> [--adopt] | status <mirror-dir>" ;;
esac
