#!/usr/bin/env bash
# start.sh and role.sh: making a role, listing, launching.
. "$(dirname "$0")/helpers.sh"

R="$TMP/pro ject \"q\" Дім"; new_repo "$R"
has "1a list with no roles" "no roles yet" "$(role "$R" list)"
out="$(role "$R" new art-director)"; check "1b new succeeds" 0 $?
has "1c new names the role file" "created .roles/art-director/role.md" "$out"
role "$R" new reviewer >/dev/null
rm="$(cat "$R/.roles/art-director/role.md")"
for w in 'docs/' CLAUDE.md role.md memory; do has "1d role.md says what goes to $w" "$w" "$rm"; done
has "1e default title" "title: Art director" "$rm"
echo mine > "$R/.roles/reviewer/role.md"
out="$(role "$R" new reviewer)"; check "1f an existing role is refused" 3 $?
check "1g and kept" mine "$(cat "$R/.roles/reviewer/role.md")"
for n in ../x A.b "a b" -x "" Upper; do
    out="$(role "$R" new "$n")"; check "1h bad name refused: [$n]" 2 $?
done
check "1i nothing written outside" no "$([ -e "$R/x" ] && echo yes || echo no)"

fill "$R" art-director "Art director" "How it looks" "Visual style"
out="$(role "$R" list)"
has "2a list shows the zone" "How it looks" "$out"
has "2b list shows the command" "bash .roles/start.sh art-director" "$out"

start "$R" art-director --resume "id with space" >/dev/null; g="$(seen)"
M="$R/.roles/art-director/memory"; J="$(printf '%s' "$M" | sed 's/"/\\"/g')"
has "3a role file in the system prompt" "arg=--append-system-prompt-file
arg=$R/.roles/art-director/role.md" "$g"
has "3b own memory, path escaped for JSON" "arg=--settings
arg={\"autoMemoryDirectory\":\"$J\"}" "$g"
has "3c arguments passed on unsplit" "arg=--resume
arg=id with space" "$g"
has "3d role in the environment" "role=art-director" "$g"
has "3e session name" "arg=--name
arg=art-director" "$g"
check "3f memory folder made" yes "$([ -d "$M" ] && echo yes || echo no)"
mkdir -p "$R/sub"; rm -f "$FAKE_OUT"; (cd "$R/sub" && bash ../.roles/start.sh art-director)
has "3g runs in the project root from anywhere" "cwd=$R
" "$(seen)"
start "$R" reviewer >/dev/null; case "$(seen)" in *art-director*) x=yes ;; *) x=no ;; esac
check "3h another role gets nothing of this one" no "$x"

for n in nobody ../art-director "" "art-director/../reviewer"; do
    out="$(start "$R" "$n")"; check "4a refused: [$n]" 2 $?
    has "4b with the list of roles: [$n]" "art-director" "$out"
    check "4c claude not started: [$n]" "" "$(seen)"
done
for f in --settings --settings=x --system-prompt --system-prompt-file=x --append-system-prompt --append-system-prompt-file --agent --agent=x; do
    start "$R" art-director "$f" >/dev/null; check "4d refused flag $f" 2 $?
    check "4e claude not started: $f" "" "$(seen)"
done

echo note > "$M/MEMORY.md"
git -C "$R" add -A; tracked="$(git -C "$R" -c core.quotepath=off ls-files)"
has "5a role.md is in git" ".roles/art-director/role.md" "$tracked"
case "$tracked" in *memory*) x=yes ;; *) x=no ;; esac; check "5b memory is not" no "$x"
x="$(cat "$R/.roles/start.sh" "$R/.roles/.gitignore" "$R"/.roles/*/role.md | grep -cF "$TMP")"
check "5c no machine path in the files" 0 "$x"
git -C "$R" commit -qm init; git -C "$R" worktree add -q "$TMP/wt" -b wt   # a fixture repo, removed with TMP
start "$TMP/wt" art-director >/dev/null
has "5d a worktree uses the main tree's memory" "$J" "$(seen)"
has "5e and its own role.md" "arg=$TMP/wt/.roles/art-director/role.md" "$(seen)"

N="$TMP/nogit"; mkdir -p "$N"; role "$N" new dba >/dev/null
start "$N" dba >/dev/null; has "6a outside git" "$N/.roles/dba/memory" "$(seen)"
echo '# old' > "$N/.roles/start.sh"
has "6b list reports an outdated start.sh" "role.sh update" "$(role "$N" list)"
role "$N" new other >/dev/null; check "6c new leaves it alone" '# old' "$(cat "$N/.roles/start.sh")"
role "$N" update >/dev/null; cmp -s "$N/.roles/start.sh" "$P/templates/start.sh"; check "6d update replaces it" 0 $?
printf 'keep' > "$N/.roles/.gitignore"; role "$N" new third >/dev/null
check "6e an existing .gitignore gains the line" "keep
*/memory/" "$(cat "$N/.roles/.gitignore")"

mkdir -p "$TMP/ro"; chmod 500 "$TMP/ro"
for h in "$TMP/none" "$TMP/ro"; do
    d="$TMP/h$(basename "$h")"; new_repo "$d"
    HOME="$h" role "$d" new dba >/dev/null; HOME="$h" start "$d" dba >/dev/null
    has "7 works with HOME=$(basename "$h")" "role=dba" "$(seen)"
done
x="$(grep -nE '(^|[|;( ])sort( |$)' "$S"/*.sh "$P"/hooks/*.sh "$P"/templates/*.sh | grep -vE 'LC_ALL=C sort|:[0-9]+: *#' || true)"
check "8 no bare sort" "" "$x"
finish
