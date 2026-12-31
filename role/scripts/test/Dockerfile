# Test image for the role plugin: the repo's usual Alpine/busybox target (bash:5) plus git,
# which the worktree cases need, plus gawk and mawk: run.sh runs every suite again under each
# (PLUG-211). Build once:
#   docker build -t role-test role/scripts/test
FROM bash:5
RUN apk add --no-cache git gawk mawk
