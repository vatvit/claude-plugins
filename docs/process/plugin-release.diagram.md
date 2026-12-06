---
title: Plugin release — paper prototype graph
description: The nodes of the plugin-release prototype and their dependencies; shape = kind, colour = automation level.
---

```mermaid
flowchart TD
    change[/"change<br/><i>input, made in a task</i>"/]
    plugins{{"plugin-release · plugins<br/>question · L2"}}

    subgraph ONE["each · map → plugin-release-one per plugin"]
        bump{{"bump<br/>question · L2"}}
        purpose{{"purpose-changed<br/>question · L2"}}
        version["version<br/>L2 → L4 candidate"]
        upgrading["upgrading<br/>L2 · when: major<br/>or action needed"]
        description["description<br/>L2 · when:<br/>purpose-changed = yes"]
        check[["check<br/>L4 · check-descriptions.sh"]]
        subgraph FREE["independent"]
            tests[["tests<br/>L4 · suite in docker"]]
            standalone[["standalone<br/>L4 · no siblings"]]
            keywords["keywords<br/>L2"]
            triggers["triggers<br/>L2"]
            rootreadme["root-readme<br/>L2 · when: worth a line"]
        end
        bump --> version
        bump --> upgrading
        purpose --> description
        version --> check
        upgrading --> check
        description --> check
        purpose ~~~ tests
    end

    approve(["plugin-release · approve<br/>approval · L0 · user<br/><i>digest of every AI node above</i>"])
    commit["plugin-release · commit<br/>action · L2"]
    push(["plugin-release · push<br/>approval · L0 · user"])

    change --> plugins --> ONE --> approve --> commit --> push

    classDef human fill:#fde2c8,stroke:#c2410c,color:#111
    classDef ai fill:#dbeafe,stroke:#1d4ed8,color:#111
    classDef script fill:#dcfce7,stroke:#15803d,color:#111
    class approve,push human
    class plugins,commit,bump,purpose,keywords,triggers,rootreadme,version,description,upgrading ai
    class tests,standalone,check script
```
