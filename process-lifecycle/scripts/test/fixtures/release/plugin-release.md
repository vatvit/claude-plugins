---
process: plugin-release
version: 0.1
title: Release the plugins a change touches
inputs: [change]
outputs: [release-commit]
---

### plugins
kind: question
level: L2                 # AI proposes from the diff, the user confirms
needs: [change]
out: the list of plugins whose files changed
Which plugins does the change touch?

### each
kind: map
needs: [plugins]
run: plugin-release-one
each: plugin in plugins

### approve
kind: approval
needs: [each]
by: user
options: accepted | redo
Show the digest: per plugin the version jump, the changed description, trigger and README lines, the
Upgrading entry, the test results. The user approves, or names what to redo.

### commit
kind: action
level: L2
needs: [approve]
when: approve = accepted
done: one commit per plugin, message `release(<plugin>): <version> — <what changed> (<task id>)`

### push
kind: approval
needs: [commit]
by: user                  # pushing is the user's call, never the process's
