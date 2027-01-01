# status part: members' roles, for those who assign by them: the coordinator and every lead (PLUG-221, PLUG-222). Sourced by status.sh.
roles_status() {
    local n r z d out=""
    [ -n "$ME" ] && { [ "$(sess_get "$ME" role)" = coordinator ] || [ -n "$(people_of "$ME")" ]; } || return 0
    for n in $(sess_names); do
        r="$(role_get "$n" role)"; [ -n "$r" ] || continue
        z="$(role_get "$n" zone)"; d="$(role_get "$n" decides)"
        out="$out  $(speaker_of "$n"): ${z:-no zone given} · ${d:+decides: }${d:-advises only}
"
    done
    [ -z "$out" ] || printf 'roles:\n%s' "$out"
}
roles_status
