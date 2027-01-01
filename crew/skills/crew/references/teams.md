# Leads and their teams

One crew, one coordinator, and as many teams as the project needs: several side by side, or a specialist who leads
people of its own. A member's **lead** gives it tasks, accepts its work and answers its questions. Without any lead
set, the coordinator is everybody's lead and none of this applies.

- **Lead**: a member that someone else names as theirs. There is no position to declare.
- **Worker-lead**: a lead that has a lead itself. Its workers have no people of their own; crew refuses a third level,
  because each level retells the task, loses detail and costs tokens.
- **Coordinator**: the one lead that also looks after the shared tree: commits, pushes, contested files, slots, `watch`.
  Leads are otherwise equal, and it assigns no work to another top lead.
- A member with no lead and no people is in the coordinator's team.

| Command | Does |
|---------|------|
| `lead` | the teams as a tree (also in `status`) |
| `lead <name>` / `lead --clear` | sets your own lead, or none. On the user's word |
| `lead <name> --for <member>` | the coordinator sets another member's, also on the user's word |
| `task <ID> --for <member>` | a lead assigns to its own people only |
| `msg ask "<question>" --send` | a question to your lead, with the answer you propose |
| `msg handoff --for <member> --send` | passes work you accepted on to the coordinator |

`msg status`, `decision`, `ask` and `handoff` go to your lead by themselves, holds and slots to the coordinator.
When a lead leaves, its people go to its own lead, else to the coordinator, and get a message.

## Who does what

| | User | Lead | Worker | Worker-lead | Worker of a worker-lead |
|---|---|---|---|---|---|
| Above it | nobody | user | lead | lead | worker-lead |
| Gets tasks from | – | user | lead | lead | worker-lead |
| Assigns tasks | to leads | to its workers and worker-leads | no | to its workers | no |
| Does tasks itself | no | may | yes | may | yes |
| Hands work to | – | user | lead | lead: the team's result | worker-lead |
| Accepts work | the result | its team's | no | its team's | no |
| Settles disputes | goal and scope; between teams | in its team | no | in its team | no |
| Takes questions to | decides finally | a fitting role in its team, then the user | lead | a fitting role in its team, then its lead | worker-lead |
| Commit and push | decides who and how | the coordinator, for everyone | no | no | no |

The commit row is `committer=coordinator`; the other modes keep their meaning ([config.md](config.md)).

## Handing work over

The worker sends its hand-off to its lead. The lead checks it and passes it **straight to the coordinator** with
`msg handoff --for <member>`, past any lead above: fewer retellings. A worker-lead tells its own lead once, when the
team's task is ready.

## Questions

1. Settle what is in your own zone. Pass on only the rest, **one level up**, with the answer you propose.
2. A lead first looks for a member whose role fits, and connects the two directly with a copy to itself: "w1 asks X,
   answer it and copy me". It does not retell.
3. Inside what a role `decides`, that role's answer is final and the lead does not redo it. Elsewhere, its own zone
   included, the role gives an opinion and the lead decides. A change of goal or scope is the user's.
4. The lead brings its team's questions to the user together, and passes the answer down word for word.

Anyone may ask a member of any team directly. A question is not a task: when the answer takes real work, that
member's own lead makes it one. Matters of the shared tree go straight to the coordinator.

**Straight to the user** only when the user's permission is needed, when the lead does not answer and work stands still,
or when you think the lead's decision harms the project's goal; then tell the lead too.

While you wait, go on with what does not depend on the answer. The user may write to anyone; a member whose task the
user changed tells its lead.

## Disputes

1. Each side sends one reply with its reason and proposal. No second round.
2. Inside one role's `decides`, that role's word is final.
3. Otherwise the lead of both decides and records it (`msg decision --by lead`). A lead is no judge where its own zone is
   one side: the next level up decides, for a top lead the user.
4. Between teams the two leads agree, else the user decides. So does anything that changes the goal or scope.

## Which role a lead should have

Place and role are independent: a role gives no authority over people, and a place gives no expertise. A
recommendation, not a limit:

- a **top lead** has no role, or a broad one (product, architect): with a narrow one it leans to its own zone;
- a **worker-lead** has the narrow role of its team's zone: that is why it leads.

Who leads whom is kept by crew, never in a role's `role.md`.
