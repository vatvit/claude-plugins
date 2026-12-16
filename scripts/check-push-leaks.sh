#!/usr/bin/env bash
# check-push-leaks.sh — the repo is public: refuse a push whose new commits carry a word from a local deny list.
#
#   check-push-leaks.sh install            put the pre-push hook in place (never over a different one)
#   check-push-leaks.sh range <rev-list>   check commits by hand, e.g. `range origin/main..HEAD`
#   check-push-leaks.sh staged [--also <file>] [--message <file>]
#                                          check what is staged, and a commit message, before committing
#                                          (mirror-export.sh's gate); --also adds patterns from a file
#   (as the hook)                          git runs it with <remote> <url>, refs on stdin
#
# The deny list is local and never committed: naming the words in a public repo would leak them. It lives in
# the clone's git dir, `$(git rev-parse --git-common-dir)/push-deny`: one extended regex per line, matched
# case-insensitively; blank lines and lines starting with # are skipped. No list means no push: the hook
# fails closed and says how to make one (an empty file is a valid, deliberate list).
#
# Checked in each new commit: the message, author and committer, every path it touches, and every line it
# adds, named <path>:<line>. A removed line is not checked: a commit that takes a word out must be able to go.
set -euo pipefail

die() { echo "check-push-leaks: $*" >&2; exit 2; }
gitdir() { git rev-parse --git-common-dir; }
list_file() { echo "$(gitdir)/push-deny"; }

# The patterns, comments and blanks stripped, into $1, then those of the --also file. Returns 1 when the
# list file is missing and there is no --also file.
ALSO=""
load_patterns() {
    local f; f="$(list_file)"
    : > "$1"
    [ -f "$f" ] || [ -n "$ALSO" ] || return 1
    [ ! -f "$f" ] || grep -v -E '^[[:space:]]*(#|$)' "$f" >> "$1" || true
    [ -z "$ALSO" ] || grep -v -E '^[[:space:]]*(#|$)' "$ALSO" >> "$1" || true
    return 0
}

# A diff on stdin → "<path>\t<path>" per file it names and "<path>:<line>\t<text>" per line it adds.
diff_lines() {
    awk '
        # a file header runs from "diff --git" to its first "@@"; only there are ---/+++ names, not content
        /^diff --git / { head = 1; next }
        /^@@/ { head = 0; n = $0; sub(/^@@ -[0-9,]+ \+/, "", n); sub(/[^0-9].*/, "", n); n += 0; next }
        head && /^(\+\+\+|---) / { q = substr($0, 5); sub(/^[ab]\//, "", q)
                                  if (q != "/dev/null") { p = q; print "path\t" p }; next }
        head && /^rename (from|to) / { q = $0; sub(/^rename (from|to) /, "", q); p = q; print "path\t" q; next }
        head { next }
        /^\+/ { print (p == "" ? "?" : p) ":" n "\t" substr($0, 2); n++; next }
        /^ / { n++ }
    '
}

# One commit → tab lines "<where>\t<text>" on stdout: message, people, paths, added lines.
commit_lines() {
    local c="$1" parents
    git log -1 --format='%B' "$c" | sed 's/^/message	/'
    git log -1 --format='author	%an <%ae>%ncommitter	%cn <%ce>' "$c"
    parents="$(git rev-list --parents -n 1 "$c" | awk '{print NF - 1}')"
    if [ "$parents" -gt 1 ]; then
        git diff --no-color --no-ext-diff "$c^1" "$c"
    else
        git show --format= -p --no-color --no-ext-diff "$c"
    fi | diff_lines
}

# staged [--message <file>]: what is staged and the message it would be committed with; return 1 on a hit.
staged() {
    local pat msg="" out
    while [ $# -gt 0 ]; do
        case "$1" in
            --also) [ $# -ge 2 ] || die "--also needs a file"; ALSO="$2"; shift 2 ;;
            --message) [ $# -ge 2 ] || die "--message needs a file"; msg="$2"; shift 2 ;;
            *) die "staged: unknown argument: $1" ;;
        esac
    done
    pat="$(mktemp)"
    if ! load_patterns "$pat"; then rm -f "$pat"; echo "check-push-leaks: no deny list at $(list_file)." >&2; return 1; fi
    if [ ! -s "$pat" ]; then rm -f "$pat"; return 0; fi
    out="$( { [ -z "$msg" ] || sed 's/^/message	/' "$msg"; git diff --cached --no-color --no-ext-diff | diff_lines; } \
        | grep -i -E -f "$pat" || true)"
    rm -f "$pat"
    [ -n "$out" ] || return 0
    printf '%s\n' "$out" | while IFS= read -r line; do printf '  %s\n' "$(printf '%s' "$line" | cut -c1-160)"; done
    echo "check-push-leaks: the staged change above carries a word from the deny list." >&2
    return 1
}

# check <rev-list args…>: report every hit, return 1 if any.
check() {
    local pat hits=0 c out
    pat="$(mktemp)"
    if ! load_patterns "$pat"; then
        rm -f "$pat"
        echo "check-push-leaks: no deny list at $(list_file) — push refused." >&2
        echo "  Write one word or regex per line there (an empty file allows everything), then push again." >&2
        return 1
    fi
    if [ ! -s "$pat" ]; then rm -f "$pat"; return 0; fi
    for c in $(git rev-list "$@"); do
        out="$(commit_lines "$c" | grep -i -E -f "$pat" || true)"
        [ -n "$out" ] || continue
        hits=1
        echo "$out" | while IFS= read -r line; do
            printf '  %s  %s\n' "$(git rev-parse --short "$c")" "$(printf '%s' "$line" | cut -c1-160)"
        done
    done
    rm -f "$pat"
    if [ "$hits" -eq 1 ]; then
        echo "check-push-leaks: the commits above carry a word from the deny list ($(list_file))." >&2
        echo "  The repo is public. Rewrite them before pushing; do not bypass with --no-verify." >&2
        return 1
    fi
    return 0
}

# As the pre-push hook: stdin has "<local ref> <local sha> <remote ref> <remote sha>" per ref.
hook() {
    local remote="$1" lref lsha rref rsha zero failed=0
    zero="0000000000000000000000000000000000000000"
    while read -r lref lsha rref rsha; do
        [ "$lsha" = "$zero" ] && continue                  # a deletion pushes no content
        if [ "$rsha" != "$zero" ] && git cat-file -e "$rsha^{commit}" 2>/dev/null; then
            check "$rsha..$lsha" || failed=1
        else
            check "$lsha" --not --remotes="$remote" || failed=1
        fi
    done
    return "$failed"
}

install() {
    local dir hook self
    dir="$(git rev-parse --git-path hooks)"; hook="$dir/pre-push"
    self='exec bash "$(git rev-parse --show-toplevel)/scripts/check-push-leaks.sh" "$@"'
    mkdir -p "$dir"
    if [ -f "$hook" ]; then
        grep -q 'check-push-leaks.sh' "$hook" && { echo "pre-push hook already installed: $hook"; return 0; }
        die "$hook exists and is not this check; add this line to it yourself: $self"
    fi
    printf '#!/usr/bin/env bash\n%s\n' "$self" > "$hook"
    chmod +x "$hook"
    echo "installed: $hook"
    [ -f "$(list_file)" ] || echo "next: write the deny list, one regex per line: $(list_file)"
}

case "${1:-}" in
    install) install ;;
    range)   shift; [ $# -gt 0 ] || die "range needs a rev-list, e.g. origin/main..HEAD"; check "$@" ;;
    staged)  shift; staged "$@" ;;
    -h|--help) sed -n '2,18p' "$0" ;;
    *)       [ $# -ge 1 ] || die "run as the pre-push hook, or: install | range <rev-list>"; hook "$1" ;;
esac
