#!/usr/bin/env bash
# Work in a copy, land with a merge-or-refuse apply. Unfinished or failing work never sits in the
# shared tree, where it would fail every other session's checks.
#
# A copy is a detached git worktree of the shared repo at a named commit (no branch), in
# .worktrees/<repo>-<name> (PLUG-065): it shares the repo's objects, has its own private index, and
# records its base in its own git dir (crew-copy). Every file decision goes through ONE function,
# resolve3, used by both `apply` (copy → tree) and `rebase` (tree's new HEAD → copy).
# A copy made before 2.1 is a `git clone --shared` with .git/crew-copy; status, rebase and apply
# still take one by its folder.
# help: copy new <name> [--at COMMIT] — make a copy at a named commit (default HEAD), in .worktrees/<repo>-<name>
# help: copy status <name> — files the copy changed against its base, each on the tree / landed in <sha> / in the tree (merged) / not landed
# help: copy rebase <name> [--ours <path...>] — move the copy onto the commit the tree is on now (merge or refuse); --ours: conflicts you resolved in the copy
# help: copy remove <name> — delete the copy, naming the commit that holds each file; refused while a file is in no commit
# help: apply <name> [path...] — land the copy into the shared tree: take, 3-way merge, or refuse all

[ -n "${CREW_LIB_DIR:-}" ] || . "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib.sh"

# copy_dir <name|dir> — the copy's folder: crew's worktree of that name, else the argument as a path
copy_dir() {
    local d
    if valid_name "$1"; then d="$(crew_wt_dir "$1")"; [ -d "$d" ] && { echo "$d"; return 0; }; fi
    echo "$1"
}
copy_check() { # <dir> — dies unless it is a crew copy of THIS repo, and the dir is that copy's top
    local top
    top="$(git -C "$1" rev-parse --path-format=absolute --show-toplevel 2>/dev/null)" || true
    [ -n "$top" ] && [ "$top" = "$(cd "$1" && pwd -P)" ] && [ -f "$(crew_wt_metafile "$1")" ] \
        || die "$1 is not a crew copy (make one: copy new <name>)"
    [ "$(crew_wt_meta "$1" root)" = "$ROOT" ] || die "$1 is a copy of $(crew_wt_meta "$1" root), not of $ROOT"
    [ -z "$(crew_wt_meta "$1" task)" ] || die "$1 is a task worktree, not a copy: crew tree sync|merge|remove $(crew_wt_meta "$1" task)"
}

# copy_changes <dir> — every path the copy changed against its base, NUL-free, one per line
copy_changes() {
    local base; base="$(crew_wt_meta "$1" base)"
    { git -C "$1" diff -z --name-only --no-renames "$base" --; git -C "$1" ls-files -z --others --exclude-standard; } \
        | tr '\0' '\n' | awk 'NF && !seen[$0]++' | crew_link_filter ''
}

# blob_at <commit> <path> <out> — the path's content at commit into out; returns 1 when absent
blob_at() { git -C "$ROOT" cat-file -e "$1:$2" 2>/dev/null || return 1; git -C "$ROOT" cat-file blob "$1:$2" > "$3"; }
# The exec bit is part of a change (PLUG-158): content alone said "already there" for a `chmod +x`, and
# `cp` onto an existing file keeps the target's mode. One 3-way rule, used by apply and rebase:
# the result gets the copy's bit when the copy changed it against its base, else the tree's.
x_at() { case "$(git -C "$ROOT" ls-tree "$1" -- "$2" 2>/dev/null)" in 100755*) echo 1 ;; *) echo 0 ;; esac; }
x_of() { if [ -n "$1" ] && [ -x "$1" ]; then echo 1; else echo 0; fi; }
x_want() { if [ "$1" != "$2" ]; then echo "$1"; else echo "$3"; fi; }   # <copy> <base> <tree>
set_x() { if [ "$2" = 1 ]; then chmod +x "$1"; else chmod -x "$1"; fi; }  # <file> <0|1>

same_file() { # <a|""> <b|""> — "" means absent
    [ -z "$1" ] && [ -z "$2" ] && return 0
    [ -n "$1" ] && [ -n "$2" ] && cmp -s "$1" "$2"
}
has_nul() { [ "$(tr -d '\000' < "$1" | wc -c)" -ne "$(wc -c < "$1")" ]; }

# resolve3 <target> <base> <incoming> <out> — each a file or "" (absent). Prints one decision:
#   same      target already equals incoming: nothing to do
#   take      target is still the base: incoming wins (out holds it, or the decision is "delete")
#   delete    as take, but incoming deleted the file
#   keep      incoming did not change it: target stays
#   merged    both changed it, a clean 3-way merge is in out
#   conflict  both changed it and they clash (or one side deleted, or binary)
resolve3() {
    local t="$1" b="$2" c="$3" out="$4"
    if same_file "$c" "$t"; then echo same; return; fi
    if same_file "$t" "$b"; then
        if [ -z "$c" ]; then echo delete; else cp "$c" "$out"; echo take; fi; return
    fi
    if same_file "$c" "$b"; then echo keep; return; fi
    if [ -z "$t" ] || [ -z "$b" ] || [ -z "$c" ] || has_nul "$t" || has_nul "$b" || has_nul "$c"; then echo conflict; return; fi
    if git merge-file -p -q "$t" "$b" "$c" > "$out" 2>/dev/null; then echo merged; else echo conflict; fi
}

copy_new() { # <name> [--at commit]
    local name="$1" at=HEAD sha dir; shift
    valid_name "$name" || die "copy new <name>: letters, digits, . _ - (the copy goes to $CREW_WT/${ROOT##*/}-<name>)"
    [ "${1:-}" = --at ] && at="${2:?--at COMMIT}"
    sha="$(git -C "$ROOT" rev-parse -q --verify "$at^{commit}")" || die "no such commit: $at"
    dir="$(crew_wt_add "$name" --detach "$sha")" || exit 1
    crew_wt_write_meta "$dir" "$sha" "$(now)" "$(caller_name)"
    echo "copy: $dir at $(git -C "$ROOT" rev-parse --short "$sha") — work and test there; land with: apply $name"
    crew_wt_ready "$dir"
}

# copy_verdicts <dir> — "<path>\t<where>" per changed path: where the copy's version of it is kept.
#   tree    the tree's file equals the copy's
#   <sha>   the oldest commit on the branch since the copy's base whose version equals the copy's (PLUG-109:
#           landed work the tree changed again since is still landed; comparing with the tree alone kept
#           such a copy forever, and --force does not override that)
#   merged  in no commit whole, but in the tree: the 3-way merge of base, copy and tree gives the tree back,
#           exec bit included (PLUG-170: a stale copy's change landed together with other edits)
#   ""      in no commit: work the tree does not have. An untracked scratch file is that too, since no
#           commit proves it is kept anywhere; scratch that is not work goes in .git/info/exclude
copy_verdicts() {
    local f c t base sha w
    base="$(crew_wt_meta "$1" base)"; w="$(mktemp -d)"
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        [ -e "$1/$f" ] && c="$1/$f" || c=""
        [ -e "$ROOT/$f" ] && t="$ROOT/$f" || t=""
        if same_file "$c" "$t" && { [ -z "$c" ] || [ "$(x_of "$c")" = "$(x_of "$t")" ]; }; then printf '%s\ttree\n' "$f"; continue; fi
        sha="$(copy_landed_in "$base" "$f" "$c")"
        [ -n "$sha" ] || ! copy_merged "$base" "$f" "$c" "$t" "$w" || sha=merged
        printf '%s\t%s\n' "$f" "$sha"
    done <<EOF
$(copy_changes "$1")
EOF
    rm -rf "$w"
}
# copy_merged <base> <path> <copy file|""> <tree file|""> <workdir> — 0 when the copy's change is already in the
# tree: resolve3, the one merge rule, merges base→copy into the tree cleanly and gets the tree back, and the
# exec bit it would give is the tree's
copy_merged() {
    local b="" d
    [ -n "$3" ] && [ -n "$4" ] || return 1
    blob_at "$1" "$2" "$5/base" && b="$5/base"
    d="$(resolve3 "$4" "$b" "$3" "$5/out")"
    [ "$d" = merged ] && cmp -s "$5/out" "$4" \
        && [ "$(x_want "$(x_of "$3")" "$(x_at "$1" "$2")" "$(x_of "$4")")" = "$(x_of "$4")" ]
}
# copy_landed_in <base> <path> <copy file|""> — short sha of the oldest commit in base..HEAD whose <path>
# is the copy's version ("" = deleted), exec bit included (PLUG-158), or nothing
copy_landed_in() {
    local want="" sha
    [ -z "$3" ] || want="$(git -C "$ROOT" hash-object --path="$2" -- "$3")" || return 0
    for sha in $(git -C "$ROOT" rev-list --reverse "$1..HEAD" -- "$2"); do
        [ "$(git -C "$ROOT" rev-parse -q --verify "$sha:$2" 2>/dev/null)" = "$want" ] \
            && { [ -z "$3" ] || [ "$(x_at "$sha" "$2")" = "$(x_of "$3")" ]; } \
            && { git -C "$ROOT" rev-parse --short "$sha"; return 0; }
    done
    return 0
}
verdict_text() { awk -F'\t' 'NF { print "  " $1 " — " ($2 == "tree" ? "on the tree" : $2 == "merged" ? "in the tree (its change merged)" : $2 == "" ? "not landed" : "landed in " $2) }'; }
verdict_lost() { awk -F'\t' 'NF && $2 == "" { print $1 }'; }   # verdicts on stdin -> the paths not landed
# copy_unlanded <dir> — the paths where the copy holds something neither the tree nor a commit has
copy_unlanded() { copy_verdicts "$1" | verdict_lost; }
copy_remove() { # <dir>
    local v lost d wts
    d="$(cd "$1" && pwd -P)" || die "no such copy: $1"
    wts="$(git -C "$ROOT" worktree list --porcelain)"
    printf '%s\n' "$wts" | grep -qxF "worktree $d" \
        || die "$1 is not a worktree copy (a copy made before 2.1 is a clone: delete its folder yourself)"
    v="$(copy_verdicts "$1")"
    lost="$(printf '%s\n' "$v" | verdict_lost)"
    [ -z "$lost" ] || die "$1 has work the tree does not — land it (apply), or drop those files in the copy first (scratch that is not work: list it in $(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir)/info/exclude):
$(printf '%s\n' "$lost" | sed 's/^/  /')"
    printf '%s\n' "$v" | verdict_text
    git -C "$ROOT" worktree remove --force "$1" || die "git worktree remove $1 failed"
    echo "copy: removed $1"
}

copy_status() {
    local base n; base="$(crew_wt_meta "$1" base)"; n="$(copy_changes "$1" | grep -c . || true)"
    echo "copy: $1 based on $(git -C "$ROOT" rev-parse --short "$base") (tree is at $(git -C "$ROOT" rev-parse --short HEAD)) · $n changed"
    copy_verdicts "$1" | verdict_text
    [ "$base" = "$(git -C "$ROOT" rev-parse HEAD)" ] || echo "  (stale: rebase before applying — copy rebase $1)"
    return 0
}

# --- rebase: the tree's new HEAD into the copy ------------------------------------------------------
copy_rebase() { # <dir> [path...] — the paths are --ours: conflicts already resolved in the copy, kept as they are
    local dir="$1" old new f w d r t b c p n=0 bad=0 clash="" kept=""
    shift
    old="$(crew_wt_meta "$dir" base)"; new="$(git -C "$ROOT" rev-parse HEAD)"
    [ "$old" != "$new" ] || { echo "copy: already on $(git -C "$ROOT" rev-parse --short "$new")"; return 0; }
    w="$(mktemp -d)"; CREW_ON_EXIT="rm -rf '$w'"
    while IFS= read -r f; do
        [ -n "$f" ] || continue                                 # an unchanged copy: one blank line
        n=$((n + 1)); d="$w/$n"; mkdir -p "$d"
        printf '%s\n' "$f" > "$d/path"
        [ -e "$dir/$f" ] && cp "$dir/$f" "$d/c" && c="$d/c" || c=""
        blob_at "$old" "$f" "$d/b" && b="$d/b" || b=""
        blob_at "$new" "$f" "$d/t" && t="$d/t" || t=""
        r="$(resolve3 "$t" "$b" "$c" "$d/out")"; echo "$r" > "$d/r"
        [ -n "$c" ] && x_want "$(x_of "$c")" "$(x_at "$old" "$f")" "$(x_at "$new" "$f")" > "$d/x"
        if [ "$r" = conflict ]; then
            for p in "$@"; do [ "$p" = "$f" ] && r=ours; done
            if [ "$r" = ours ]; then echo ours > "$d/r"; kept="$kept|$f|"; else echo "copy: rebase conflict in $f" >&2; bad=1; clash="$clash $(printf %q "$f")"; fi
        fi
    done <<EOF
$(copy_changes "$dir")
EOF
    [ "$bad" -eq 0 ] || {
        echo "copy: rebase refused — nothing changed. Resolve each conflict in the copy against $(git -C "$ROOT" rev-parse --short "$new") (its version: git -C $(printf %q "$dir") show $(git -C "$ROOT" rev-parse --short "$new"):<path>), then keep yours with: copy rebase $(printf %q "$dir") --ours$clash" >&2
        return 1; }
    git -C "$dir" checkout -q -f --detach "$new" || die "checkout of $new in $dir failed"
    for d in "$w"/*; do
        [ -f "$d/path" ] || continue
        f="$(cat "$d/path")"
        case "$(cat "$d/r")" in
            take|same) [ -f "$d/c" ] && { mkdir -p "$(dirname "$dir/$f")"; cp "$d/c" "$dir/$f"; } ;;
            merged)    mkdir -p "$(dirname "$dir/$f")"; cp "$d/out" "$dir/$f" ;;
            delete)    rm -f "$dir/$f" ;;
            ours)      if [ -f "$d/c" ]; then mkdir -p "$(dirname "$dir/$f")"; cp "$d/c" "$dir/$f"; x_of "$d/c" > "$d/x"; else rm -f "$dir/$f"; fi
                       echo "copy: --ours: $f — the copy's version kept" ;;
            keep)      : ;;
        esac
        [ -f "$dir/$f" ] && [ -f "$d/x" ] && set_x "$dir/$f" "$(cat "$d/x")"
    done
    for p in "$@"; do case "$kept" in *"|$p|"*) ;; *) echo "copy: --ours: $p — no conflict there, rebased as usual" ;; esac; done
    crew_wt_write_meta "$dir" "$new" "$(crew_wt_meta "$dir" made)" "$(crew_wt_meta "$dir" by)"
    echo "copy: rebased $dir onto $(git -C "$ROOT" rev-parse --short "$new") ($n changed files carried over)"
}

# --- apply: the copy into the shared tree --------------------------------------------------------
copy_apply() { # <me> <dir> [path...]
    local me="$1" dir="$2" base f w d r t c b n=0 bad=0 taken=0 merged=0 same=0 h chk
    shift 2
    load_area land; wait_index_lock || return 1       # a peer mid-git: wait before the tree is written
    base="$(crew_wt_meta "$dir" base)"
    [ "$base" = "$(git -C "$ROOT" rev-parse HEAD)" ] || note "the copy is based on $(git -C "$ROOT" rev-parse --short "$base"), the tree is at $(git -C "$ROOT" rev-parse --short HEAD) — files peers changed are 3-way merged; rebase first to test against them"
    load_area holds
    w="$(mktemp -d)"; CREW_ON_EXIT="rm -rf '$w'"
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        if [ $# -gt 0 ]; then local want=0 p; for p in "$@"; do [ "$(rel_path "$p")" = "$f" ] && want=1; done; [ "$want" -eq 1 ] || continue; fi
        n=$((n + 1)); d="$w/$n"; mkdir -p "$d"; printf '%s\n' "$f" > "$d/path"
        if declare -F holder_of >/dev/null; then
            h="$(holder_of "$f")"
            if [ -n "$h" ] && [ "$h" != "$me" ]; then echo "  refused  $f — held by $h"; bad=1; continue; fi
            if [ -z "$h" ] && hot_spot "$f"; then echo "  refused  $f — hot spot, not held: hold $f"; bad=1; continue; fi
        fi
        [ -e "$dir/$f" ] && c="$dir/$f" || c=""
        blob_at "$base" "$f" "$d/b" && b="$d/b" || b=""
        [ -e "$ROOT/$f" ] && { cp "$ROOT/$f" "$d/t"; t="$d/t"; } || t=""
        r="$(resolve3 "$t" "$b" "$c" "$d/out")"
        if [ -n "$c" ]; then
            x_of "$( [ -e "$ROOT/$f" ] && echo "$ROOT/$f")" > "$d/tx"
            x_want "$(x_of "$c")" "$(x_at "$base" "$f")" "$(cat "$d/tx")" > "$d/x"
            case "$r" in same|keep) [ -n "$t" ] && [ "$(cat "$d/x")" != "$(cat "$d/tx")" ] && r=mode ;; esac
        fi
        echo "$r" > "$d/r"
        case "$r" in
            conflict) echo "  refused  $f — changed in the tree and in the copy, and they clash"; bad=1 ;;
            same|keep) same=$((same + 1)) ;;
        esac
        # the copy's change is already in the tree, uncommitted: still ours to land (PLUG-157)
        [ "$r" = same ] && [ -n "$(git -C "$ROOT" status --porcelain -- "$f")" ] && echo "$f" >> "$w/there"
    done <<EOF
$(copy_changes "$dir")
EOF
    [ "$n" -gt 0 ] || { echo "apply: nothing to land"; return 0; }
    [ "$bad" -eq 0 ] || { echo "apply: REFUSED — nothing landed. Rebase the copy (copy rebase $dir), resolve there, apply again."; return 1; }

    # write: re-check each target is still what we merged against, keep the originals for undo
    local -a landed=()
    for d in "$w"/*; do
        [ -f "$d/path" ] || continue
        f="$(cat "$d/path")"; r="$(cat "$d/r")"
        case "$r" in same|keep) continue ;; esac
        if ! same_file "$( [ -f "$d/t" ] && echo "$d/t")" "$( [ -e "$ROOT/$f" ] && echo "$ROOT/$f")"; then
            echo "  refused  $f — changed in the tree while applying"; bad=1; break
        fi
        declare -F snapshot_save >/dev/null && snapshot_save "$me" "$f"
        mkdir -p "$(dirname "$ROOT/$f")"
        case "$r" in
            take)   cp "$d/out" "$ROOT/$f"; taken=$((taken + 1)) ;;
            merged) cp "$d/out" "$ROOT/$f"; merged=$((merged + 1)) ;;
            delete) rm -f "$ROOT/$f"; taken=$((taken + 1)) ;;
            mode)   taken=$((taken + 1)) ;;                    # content already there, only the bit differs
        esac
        [ "$r" != delete ] && [ -f "$d/x" ] && set_x "$ROOT/$f" "$(cat "$d/x")"
        echo "$f" >> "$w/written"; [ "$r" = delete ] || landed+=("$f")
    done
    chk="$(cfg landCheck)"
    if [ "$bad" -eq 0 ] && [ -n "$chk" ] && [ ${#landed[@]} -gt 0 ]; then
        echo "apply: landCheck: $chk …"
        (cd "$ROOT" && sh -c "$chk \"\$@\"" crew-landcheck "${landed[@]}") || { echo "  refused  — landCheck failed"; bad=1; }
    fi
    if [ "$bad" -ne 0 ]; then
        undo_writes "$w"
        echo "apply: REFUSED — the tree is back as it was."; return 1
    fi
    if [ -f "$w/written" ] || [ -f "$w/there" ]; then
        local -a done_paths=(); while IFS= read -r f; do done_paths+=("$f"); done < <(cat "$w/written" "$w/there" 2>/dev/null)
        claim_add "$me" "${done_paths[@]}"
    fi
    echo "apply: $taken taken, $merged merged, $same already there — landed in the shared tree; hand off: msg handoff"
}
undo_writes() { # <workdir> — put back every file written so far
    local d f
    [ -f "$1/written" ] || return 0
    for d in "$1"/*; do
        [ -f "$d/path" ] || continue; f="$(cat "$d/path")"
        grep -qxF -- "$f" "$1/written" || continue
        if [ -f "$d/t" ]; then cp "$d/t" "$ROOT/$f"; [ -f "$d/tx" ] && set_x "$ROOT/$f" "$(cat "$d/tx")"; else rm -f "$ROOT/$f"; fi
    done
}

copy_main() {
    local sub="${1:-}" dir p; [ $# -gt 0 ] && shift
    crew_init
    case "$sub" in
        new)    [ -n "${1:-}" ] || die "copy new <name> [--at COMMIT]"; copy_new "$@" ;;
        status) dir="$(copy_dir "${1:?copy status <name>}")"; copy_check "$dir"; copy_status "$dir" ;;
        rebase) dir="$(copy_dir "${1:?copy rebase <name> [--ours <path...>]}")"; shift; copy_check "$dir"
                case "${1:-}" in --ours) shift; [ $# -gt 0 ] || die "--ours needs the paths you resolved" ;; "") ;; *) die "copy rebase <name> [--ours <path...>]" ;; esac
                local -a ours=(); for p in "$@"; do ours+=("$(rel_path "$p")"); done
                copy_rebase "$dir" ${ours[@]+"${ours[@]}"} ;;
        remove) dir="$(copy_dir "${1:?copy remove <name>}")"; copy_check "$dir"
                with_lock apply copy_remove "$dir" ;;
        apply)  need_active; dir="$(copy_dir "${1:?apply <name> [path...]}")"; shift; copy_check "$dir"
                with_lock apply copy_apply "$(me)" "$dir" "$@" ;;
        *) die "copy new|status|rebase|remove <name>, or apply <name>" ;;
    esac
}

if is_main; then set -euo pipefail; copy_main "$@"; fi
