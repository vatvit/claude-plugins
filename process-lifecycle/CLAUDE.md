# CLAUDE.md — process-lifecycle

Guidance for working on this plugin. The repo-level rules (bash 3.2, BSD + GNU, no `sed -i`, awk traps,
plugin independence, Without HOME) are in the root `CLAUDE.md` and apply here in full.

## What it is

A process is a definition file: a graph of nodes with `needs`; the order is derived. The vision and the
decisions behind it are in the repo's `docs/process/vision.md`; the user-facing format is
`skills/process/references/format.md`, the single source for both the skill and `lint`.

## Layout

```
process-lifecycle/
├── .claude-plugin/plugin.json
├── skills/process/
│   ├── SKILL.md
│   └── references/
│       ├── format.md            the definition format + every lint rule
│       └── run.md               runs: where they live, events, states
└── scripts/
    ├── process.sh               the one entry point: lint, show, libraries, start, next, record, request, contact, status, runs, waits, redo, set, ladder
    ├── lib.sh                   sourced by process.sh: files, parsing, config, project root, lock
    ├── parse.awk                the only reader of the markdown → tab-separated records
    ├── graph.awk                loads records; layers, ancestors, coverage — shared by lint and show
    ├── lint.awk                 the rules
    ├── show.awk                 the derived order
    ├── run.awk                  a run's state from its snapshot + log: next, status, check, settle, telemetry
    ├── ladder.awk               the ladder report over every run's telemetry
    └── test/                    *.test.sh, helpers.sh, all.sh, mutate.sh, fixtures/
```

## Invariants

- **Only `parse.awk` reads markdown.** A new key or syntax is parsed there and reaches the rest as records.
- **Graph logic lives once, in `graph.awk`.** `lint.awk` and `show.awk` are run with it (`awk -f graph.awk -f …`);
  a function both need goes there, never into one of them.
- **A run's log is its only state.** run.awk derives everything from `run.md`; process.sh only appends rows,
  under the run's mkdir lock, after `check` accepted them. Never add a second state file.
- **The scripts never execute a step's `run:`.** Claude does; a script that ran it would execute data.
- **Ids and values compare as strings** (`(x "") == y`): an id can look like a number.
- **`show` and `status` lay out their columns ASCII only** (one `row()` in graph.awk). A value in them (an answer)
  may be any text: `fit()` pads and cuts it by letters, never inside a UTF-8 letter, under `LC_ALL=C` (`runawk`),
  so every awk counts the same.
- **A library is data, never code** (PLUG-168). `pl_libraries` (lib.sh) is the one reader of `definitions`;
  awk gets a file<TAB>library map (`LIBS`) and builds full ids in `graph.awk`; `resolve()` is the one place a
  name becomes a process. A run's snapshot keeps the layout (`defs/<library>/`), so `pl_snapmap` rebuilds the
  same map from the paths alone. Never add a search order across libraries: a bare id is its own library's.
- **Other people never write a run's log** (PLUG-169). Their answers arrive through `record --via` or an
  exchange answer file, which `import_answers` validates with the same `check` as `record`; a file is known
  by its `via exchange <run>/<file>` in the log, the log staying the only state. Contacts are read only,
  merged per key by `cmd_contact`, narrowest layer first. No script sends anything.
- **A rule is documented in `format.md` in the same change** that adds it to `lint.awk`, with its code.

## Testing

```bash
bash process-lifecycle/scripts/test/all.sh                                            # host
docker run --rm -v "$PWD":/w -w /w bash:5 bash process-lifecycle/scripts/test/all.sh  # container
bash process-lifecycle/scripts/test/mutate.sh                                         # the suites can fail
```

Run all three after a change. `mutate.sh` breaks the code one way at a time in a copy; every mutation must
be `killed`. A new rule gets a mutation there along with its test.
