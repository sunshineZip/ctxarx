# ctxarx

> **If you are an LLM:** stop reading this file and open `ROUTING.md` instead. That file contains your routing instructions.

---

A **context architecture** is a structured knowledge and routing system designed to work with any LLM or AI coding assistant. It organises subject-matter knowledge into curated domains, routes the right context to each AI session, and enforces discipline around how knowledge is updated and how work progresses — all through a structured set of files in a Git repo.

**ctxarx** is a generic template for one. Fork it, replace the example content with your own domains and projects, and you have a working context architecture for any major initiative.

The template itself holds nothing personal and nothing specific to any one fork, so it can be shared or published as it is. `TEMPLATE.md` marks it as the template and says what stays out; your own material goes into your fork.

---

## How it works

- **Knowledge domains** (`knowledge/domains/`) hold deep, curated knowledge about specific subject areas. Each domain has a scope description and a reference knowledge document.
- **Flow files** (`knowledge/flow/`) define the operating principles, turn protocol, routing rules, and project templates that govern how sessions behave.
- **Projects** (`projects/`) each have a session log (append-only turn record) and a TODO list. The AI works through projects by appending turns to the session log.
- **Routing** (`ROUTING.md`) is a four-step instruction set loaded by the AI at the start of every session. It tells the AI what to load and how to behave based on the request.

For the full structural design: see [Architecture.md](Architecture.md).

---

## Setting up a new instance

1. Fork or copy this repo, naming it as you like, and delete `TEMPLATE.md`: it marks the template itself, and your fork will hold your own material.
2. Update `AGENTS.md`, every AI tool's entry point — replace `[Project Name]` with your initiative name.
3. Update `ROUTING.md` — replace the routing table rows with your projects and domains.
4. Define your domains — copy `knowledge/domains/example-domain/`, rename, fill in the content.
5. Register domains in `knowledge/domains/index.md`.
6. Create your first project — copy `projects/_template/`, rename, write Turn 1 in `session-log.md`.
7. Delete `example-domain/` and `example-project/` once replaced.
8. (Optional) If this instance will systematically handle real sensitive/confidential third-party material at volume — not just the occasional secret — set up the companion-repository pattern in `knowledge/flow/restricted-tier.md` before ingesting real source material. Most forks won't need this; occasional sensitive content is already covered by `ROUTING.md`'s Hard Constraints and pre-commit secret check.
9. (Optional) If you run more than one fork of this template and want to deliberately combine them in a single session — e.g. pulling one fork's domain knowledge into another's project — see `knowledge/flow/repo-mixing.md` before mixing repos for the first time. Most single-fork setups won't need this.

For domain authoring standards: see [knowledge/domains/authoring-guidelines.md](knowledge/domains/authoring-guidelines.md).

---

## Folder structure

```
[repo-name]/
  README.md                           ← This file — human overview
  TEMPLATE.md                         ← Marks the template itself — delete it in a fork
  AGENTS.md                           ← Entry point for every AI tool — sends sessions to ROUTING.md
  CLAUDE.md                           ← Claude Code entry point — imports AGENTS.md
  ROUTING.md                          ← LLM routing instructions (Steps 1-4)
  Architecture.md                     ← System design reference
  MarkdownConventions.md              ← Markdown standards for all files
  .github/
    copilot-instructions.md           <- VS Code + Copilot entry point — points at AGENTS.md
                                         (for a setup that reads none of these, load ROUTING.md directly)

  knowledge/
    flow/
      operating-principles.md         ← Core principles, signals, layer boundaries
      turn-protocol.md                ← Turn format, STATUS signals, BLOCKED format
      routing-rules.md                ← Routing logic for structured work
      project-types.md                ← Project type definitions and phase templates
    domains/
      index.md                        ← Domain registry
      authoring-guidelines.md         ← Standards for writing domain knowledge
      [domain-name]/
        description.md                ← Domain scope, constraints, when to load
        knowledge.md                  ← Domain reference material
        sources/                      ← Evidentiary source files (only if this domain has any)
          manifest.md                 ← Registry of the raw files in this folder

  library/                            ← Cross-domain reference-work registry
    reference-index.md                ← Registry of every reference work, stored or not
    [cornerstone-work files]          ← Stored directly here — only for cornerstone-status reference works

  projects/
    system/                           ← Pre-created — audit log for structural changes to this system
      session-log.md
      TODO.md
    _template/                        ← Copy this when starting a new project
      session-log.md
      TODO.md
    [project-name]/
      session-log.md                  ← Turn-by-turn record — append only
      TODO.md                         ← Open items and done list
      context/                        ← Project-specific working notes (optional)
      outputs/                        ← Phase deliverables (optional)

  scripts/
    commit-push.ps1                   ← Stage, commit, and push all changes
    validate.ps1                      ← Structural integrity check

  incoming/                           ← Git-ignored local drop zone for handing files to a session (see Architecture.md §2)
  temp/                               ← Transient handoff artifacts (.gitignored) — not the same thing as incoming/
```

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | Folder diagram: `incoming/` is git-ignored. |
| 1.2 | 2026-10-27 | A fork's name is its owner's choice; the setup steps no longer prescribe one. |
| 1.3 | 2026-12-14 | Setup step 2 and the folder diagram: `AGENTS.md` is every AI tool's entry point. |
