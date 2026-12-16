# Test image for the task plugin: the repo's usual Alpine/busybox target (bash:5) plus git,
# which the git id source and the worktree suite need, plus gawk and mawk: run.sh runs every
# suite again under each, since a user's awk may be any of the three (PLUG-206). Build once:
#   docker build -t task-test task/scripts/test
FROM bash:5
RUN apk add --no-cache git gawk mawk
