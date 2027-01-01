# status part: the teams as a tree, only in a crew that has leads (PLUG-222). Sourced by status.sh.
load_area lead
if declare -F lead_tree >/dev/null && leads_any; then echo "teams:"; lead_tree | sed 's/^/  /'; fi
