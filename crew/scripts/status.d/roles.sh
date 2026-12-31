# status part: members' roles, for the coordinator, who assigns by them (PLUG-221). Sourced by status.sh.
roles_status() {
    local n r z d out=""
    [ -n "$ME" ] && [ "$(sess_get "$ME" role)" = coordinator ] || return 0
    for n in $(sess_names); do
        r="$(role_get "$n" role)"; [ -n "$r" ] || continue
        z="$(role_get "$n" zone)"; d="$(role_get "$n" decides)"
        out="$out  $(speaker_of "$n"): ${z:-no zone given} · ${d:+decides: }${d:-advises only}
"
    done
    [ -z "$out" ] || printf 'roles:\n%s' "$out"
}
roles_status
