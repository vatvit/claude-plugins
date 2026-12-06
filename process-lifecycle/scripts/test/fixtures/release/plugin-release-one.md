---
process: plugin-release-one
version: 0.1
title: Release one plugin
inputs: [plugin, change]
outputs: [plugin-ready]
---

### bump
kind: question
level: L2
needs: [change]
options: patch | minor | major
default: minor
Which version jump? Minor when a user-visible capability was added, patch otherwise.

### tests
kind: action
level: L4
needs: [plugin]
run: the plugin's suite in its docker container
done: every suite green
on-fail: fail

### standalone
kind: action
level: L4
needs: [plugin]
run: copy the plugin with no siblings and no repo root, run its suite there
done: green

### version
kind: action
level: L2                  # ladder candidate: L4
needs: [bump]
done: plugin.json and marketplace.json carry the same new version

### purpose-changed
kind: question
level: L2
needs: [change]
options: yes | no
default: no
Has what the plugin is *for* changed?

### description
kind: action
level: L2
needs: [purpose-changed]
when: purpose-changed = yes
done: at most 250 characters, identical in plugin.json and marketplace.json

### keywords
kind: action
level: L2
needs: [change]

### triggers
kind: action
level: L2                  # the overlap part is a ladder candidate: L4
needs: [change]
done: the new capability is reachable by trigger phrases in SKILL.md; no phrase owned by another plugin

### readme-worthy
kind: question
level: L2
needs: [change]
options: yes | no
default: no
Is the capability worth a line in the root README?

### root-readme
kind: action
level: L2
needs: [readme-worthy]
when: readme-worthy = yes

### project-action
kind: question
level: L2
needs: [change]
options: yes | no
default: no
Must a project that already uses the plugin do something after updating?

### upgrading
kind: action
level: L2
needs: [bump, project-action]
when: bump = major or project-action = yes
done: a `### <version>` entry in the plugin README's `## Upgrading`

### check
kind: action
level: L4
needs: [version, description, upgrading]
run: bash scripts/check-descriptions.sh
done: exit 0
on-fail: escalate
