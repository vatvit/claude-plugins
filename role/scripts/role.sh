#!/usr/bin/env bash
# role.sh — the project's roles, in .roles/
#   new <name>   make the role's folder with a role.md skeleton, and start.sh when missing (exit 3: it exists)
#   list         each role, its zone and the command that starts it
#   update       replace .roles/start.sh with this version's
set -euo pipefail
. "$(dirname "$0")/lib.sh"
usage() { echo "usage: role.sh new <name> | list | update" >&2; exit 2; }
root="$(role_root)"; R="$root/.roles"; tpl="$ROLE_PLUGIN/templates"

put_start() { mkdir -p "$R"; replace_file "$R/start.sh" < "$tpl/start.sh"; chmod 755 "$R/start.sh"; }

cmd_new() {
    local name="$1" title first
    role_slug_ok "$name" || { echo "role: not a role name: '$name' — use small letters, digits and dashes" >&2; exit 2; }
    [ ! -e "$R/$name" ] || { echo "role: $name exists: .roles/$name/ — edit its role.md" >&2; exit 3; }
    mkdir -p "$R/$name"
    if [ ! -e "$R/start.sh" ]; then put_start; echo "created .roles/start.sh"; fi
    if ! grep -qxF '*/memory/' "$R/.gitignore" 2>/dev/null; then
        # a last line without a newline must not swallow ours
        if [ -s "$R/.gitignore" ] && [ -n "$(tail -c 1 "$R/.gitignore")" ]; then echo >> "$R/.gitignore"; fi
        cat "$tpl/gitignore" >> "$R/.gitignore"; echo "updated .roles/.gitignore"
    fi
    title="$(printf '%s' "$name" | tr - ' ')"; first="$(printf '%s' "$title" | cut -c1 | tr '[:lower:]' '[:upper:]')"
    sed "s/{{TITLE}}/$first${title#?}/" "$tpl/role.md" | replace_file "$R/$name/role.md"
    chmod 644 "$R/$name/role.md"
    echo "created .roles/$name/role.md"
    echo "start: bash .roles/start.sh $name"
}

cmd_list() {
    local f n fields names=""
    for f in "$R"/*/role.md; do
        [ -f "$f" ] || continue
        n="${f%/role.md}"; names="$names${n##*/}
"
    done
    [ -n "$names" ] || { echo "no roles yet — role.sh new <name>"; return 0; }
    printf '%s' "$names" | csort | while IFS= read -r n; do
        fields="$(role_fields "$R/$n/role.md")"; f="$(printf '%s\n' "$fields" | kv zone)"
        echo "$n — ${f:-(no zone in its role.md)}"
        echo "    bash .roles/start.sh $n"
    done
    cmp -s "$R/start.sh" "$tpl/start.sh" || echo "note: .roles/start.sh differs from this version of the plugin's — role.sh update replaces it"
}

case "${1:-}" in
    new)    [ $# -eq 2 ] || usage; cmd_new "$2" ;;
    list)   cmd_list ;;
    update) put_start; echo "updated .roles/start.sh" ;;
    *)      usage ;;
esac
