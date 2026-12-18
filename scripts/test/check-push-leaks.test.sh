#!/usr/bin/env bash
# Tests for scripts/check-push-leaks.sh, through real pushes to a bare remote. Dual-target:
#   bash scripts/test/check-push-leaks.test.sh
#   docker run --rm -v "$PWD":/w -w /w bash:5 sh -c 'apk add -q git && bash scripts/test/check-push-leaks.test.sh'
set -uo pipefail
D="$(cd "$(dirname "$0")" && pwd -P)"
SRC="$D/../check-push-leaks.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; failn=0
ok()  { pass=$((pass + 1)); echo "  ok $1"; }
bad() { failn=$((failn + 1)); echo "  FAIL $1"; }
export GIT_CONFIG_NOSYSTEM=1 HOME="$T/home"; mkdir -p "$HOME"
git config --global user.name "Neutral Person"; git config --global user.email "person@example.com"
git config --global init.defaultBranch main

# repo <name>: a clone of a fresh bare remote with one pushed commit, the script and its hook installed.
repo() {
    R="$T/$1"; git init -q --bare "$R.git"; git clone -q "$R.git" "$R" 2>/dev/null
    mkdir -p "$R/scripts"; cp "$SRC" "$R/scripts/"
    ( cd "$R" && git add scripts && git commit -q -m "base" && git push -q origin main ) || exit 1
    ( cd "$R" && bash scripts/check-push-leaks.sh install > /dev/null ) || exit 1
}
commit() { ( cd "$R" && printf '%s\n' "$2" > "$1" && git add -A && git commit -q -m "${3:-change}" ); }
push() { out="$(cd "$R" && git push origin "${1:-main}" 2>&1)"; code=$?; }
deny() { printf '%s\n' "$@" > "$R/.git/push-deny"; }

repo a
commit notes.md "nothing special"
push
[ "$code" -ne 0 ] && echo "$out" | grep -q 'no deny list' && ok "no deny list: push refused, says why" || bad "no list: $code $out"
deny '# words to keep out' '' 'secretword' 'other-[0-9]+'
push
[ "$code" -eq 0 ] && ok "a clean commit goes" || bad "clean: $code $out"

commit notes.md "we met SecretWord today"
push
[ "$code" -ne 0 ] && echo "$out" | grep -q 'notes.md:1	we met SecretWord' && ok "an added line is refused, case-insensitively, with its file" || bad "line: $code $out"
( cd "$R" && git reset -q --hard origin/main )

commit plain.md "fine" "about other-42"
push
[ "$code" -ne 0 ] && echo "$out" | grep -q 'message	about other-42' && ok "a commit message is refused (regex)" || bad "message: $code $out"
( cd "$R" && git reset -q --hard origin/main )

commit secretword-plan.md "fine"
push
[ "$code" -ne 0 ] && echo "$out" | grep -q 'path	secretword-plan.md' && ok "a path is refused" || bad "path: $code $out"
( cd "$R" && git reset -q --hard origin/main )

( cd "$R" && printf 'x\n' > ok.md && git add ok.md && git -c user.email=me@secretword.test commit -q -m ok )
push
[ "$code" -ne 0 ] && echo "$out" | grep -q 'author' && ok "an author address is refused" || bad "author: $code $out"
( cd "$R" && git reset -q --hard origin/main )

commit a.md "x"; commit b.md "x"; commit a.md "secretword"; commit c.md "x"
push
[ "$code" -ne 0 ] && echo "$out" | grep -c 'secretword' | grep -q '^1$' && ok "a hit deep in several commits is found once" || bad "deep: $code $out"
( cd "$R" && git reset -q --hard origin/main )

# A word that is already public (pushed before the list existed) can be taken out.
deny ''
commit old.md "line with secretword"; push
deny 'secretword'
commit old.md "line without it"
push
[ "$code" -eq 0 ] && ok "removing a word is allowed" || bad "removal: $code $out"

( cd "$R" && git checkout -q -b topic )
commit t.md "secretword on a new branch"
push topic
[ "$code" -ne 0 ] && echo "$out" | grep -q 't.md' && ok "a new branch is checked against what the remote has" || bad "new branch: $code $out"
( cd "$R" && git reset -q --hard main && git checkout -q main )
commit u.md "clean"
push topic
[ "$code" -eq 0 ] && ok "…and a clean new branch goes" || bad "clean new branch: $code $out"

out="$(cd "$R" && bash scripts/check-push-leaks.sh range 'HEAD~1..HEAD' 2>&1)"; code=$?
[ "$code" -eq 0 ] && ok "range by hand on a clean commit" || bad "range clean: $code $out"
out="$(cd "$R" && bash scripts/check-push-leaks.sh range 'HEAD~3..HEAD' 2>&1)"; code=$?
[ "$code" -ne 0 ] && echo "$out" | grep -q 'old.md:1	line with secretword' && ok "range by hand finds an older hit" || bad "range hit: $code $out"

deny ''
commit e.md "secretword"
push
[ "$code" -eq 0 ] && ok "an empty list allows everything" || bad "empty: $code $out"

# staged: a check before committing, e.g. in a repo whose history never reaches the remote
deny 'secretword'
( cd "$R" && printf 'a\nb\nc\n' > s.md && git add s.md && git commit -q -m s && printf 'a\nsecretword here\nc\nd\n' > s.md && git add s.md )
out="$(cd "$R" && bash scripts/check-push-leaks.sh staged 2>&1)"; code=$?
[ "$code" -ne 0 ] && echo "$out" | grep -q 's.md:2	secretword here' && ok "staged: a hit names file and line" || bad "staged hit: $code $out"
( cd "$R" && git reset -q --hard HEAD && printf 'x\nother\n' > s2.md && git add s2.md )
printf 'extra\n' > "$T/also"; printf 'subject\n\nabout secretword\n' > "$T/msg"
out="$(cd "$R" && bash scripts/check-push-leaks.sh staged 2>&1)"; code=$?
[ "$code" -eq 0 ] && ok "staged: a clean change passes" || bad "staged clean: $code $out"
out="$(cd "$R" && bash scripts/check-push-leaks.sh staged --message "$T/msg" 2>&1)"; code=$?
[ "$code" -ne 0 ] && echo "$out" | grep -q 'message	about secretword' && ok "staged: the message is checked" || bad "staged msg: $code $out"
printf 'oth[e]r\n' > "$T/also"; rm -f "$R/.git/push-deny"
out="$(cd "$R" && bash scripts/check-push-leaks.sh staged --also "$T/also" 2>&1)"; code=$?
[ "$code" -ne 0 ] && echo "$out" | grep -q 's2.md:2	other' && ok "staged: --also patterns count, with no deny list" || bad "staged also: $code $out"
out="$(cd "$R" && bash scripts/check-push-leaks.sh staged 2>&1)"; code=$?
[ "$code" -ne 0 ] && ok "staged: no list and no --also is refused" || bad "staged none: $code $out"
( cd "$R" && git reset -q --hard HEAD )

# install keeps a foreign hook
repo b
printf '#!/bin/sh\necho mine\n' > "$R/.git/hooks/pre-push.tmp"; rm -f "$R/.git/hooks/pre-push"; mv "$R/.git/hooks/pre-push.tmp" "$R/.git/hooks/pre-push"
out="$(cd "$R" && bash scripts/check-push-leaks.sh install 2>&1)"; code=$?
[ "$code" -ne 0 ] && grep -q 'echo mine' "$R/.git/hooks/pre-push" && ok "install never overwrites another hook" || bad "install foreign: $code $out"
rm -f "$R/.git/hooks/pre-push"
( cd "$R" && bash scripts/check-push-leaks.sh install > /dev/null && bash scripts/check-push-leaks.sh install ) | grep -q 'already installed' && ok "install twice is a no-op" || bad "install twice"

echo "check-push-leaks: $pass passed, $failn failed"
[ "$failn" -eq 0 ]
