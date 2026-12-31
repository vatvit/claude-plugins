# Members with a role

A member may be started in a role by the role plugin: art director, reviewer, DBA. Its **position** is its place in
the crew, coordinator or worker; its **role** is its speciality. A session has one of each: `w2 worker (art-director)`.
Crew's rules win on coordination, files, git and machine time; the role says what the member looks at and how it judges.

`crew status` and every message show a member's role. For the coordinator, `status` adds each role's zone and
where its word is final. That is all another role needs to know: don't read its `role.md` or its memory, which would
mix the contexts the roles exist to keep apart. With no roles in the crew, none of this applies.

## Assigning by role (coordinator)

- Give a task to the member whose zone it falls in. A task still has one owner.
- Ask a second role to look at the result only when the change touches its zone. A small task needs no second look.
- The crew lacks a role the task needs: tell the user, with the command to start one,
  `bash .roles/start.sh <role>` in a new terminal, and what waits for it. Don't act the role yourself.

## Speaking from a role

- Judge from your own zone, and say so when a question is outside it.
- An objection carries its reason and a proposal, never only "I disagree".

## When two roles disagree

1. Each side sends one reply with its reason and proposal. No second round.
2. Inside one role's `decides`, that role's word is final.
3. Between zones, or where nobody decides, the coordinator decides and records it (`msg decision`).
4. When it changes the project's goal or scope, the user decides.
