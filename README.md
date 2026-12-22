# ctxarx

Version 1.5 | 2026-12-22 | Production

> **If you are an LLM:** stop reading this file and open `ROUTING.md` instead. That file contains your routing instructions.

---

## Document Purpose

What ctxarx is, what it needs, how to make your own copy, and its licence.

A **context architecture** is a structured knowledge and routing system designed to work with any LLM or AI coding assistant. It organises subject-matter knowledge into curated domains, routes the right context to each AI session, and enforces discipline around how knowledge is updated and how work progresses — all through a structured set of files in a Git repo.

**ctxarx** is a generic template for one. Make your own copy, replace the example content with your own domains and projects, and you have a working context architecture for any major initiative, personal or professional.

The template itself holds nothing personal and nothing specific to any one copy. `TEMPLATE.md` marks it as the template and says what stays out; your own material goes into your copy.

**Status:** shared as it is. Contributions are not accepted yet, and there is no support.

---

## Index

1. [How it works](#how-it-works)
2. [What it needs](#what-it-needs)
3. [Making your own copy](#making-your-own-copy)
4. [Licence](#licence)
5. [Version History](#version-history)

---

## How it works

- **Knowledge domains** (`knowledge/domains/`) hold deep, curated knowledge about specific subject areas. Each domain has a scope description and a reference knowledge document.
- **Flow files** (`knowledge/flow/`) define the operating principles, turn protocol, routing rules, and project templates that govern how sessions behave.
- **Projects** (`projects/`) each have a session log (append-only turn record) and a TODO list. The AI works through projects by appending turns to the session log.
- **Routing** (`ROUTING.md`) is a four-step instruction set loaded by the AI at the start of every session. It tells the AI what to load and how to behave based on the request.

For the full structural design: see [Architecture.md](Architecture.md).

---

## What it needs

- **Git**, and a GitHub account if you want the copy-and-update workflow described here.
- **PowerShell** for the scripts and git hooks: PowerShell 7 (`pwsh`) on any system, or the Windows PowerShell 5.1 built into Windows. Claude Code cloud sessions install it themselves.
- **An AI coding tool that reads `AGENTS.md`**, such as Claude Code, Codex, Cursor or GitHub Copilot. For a setup that reads none of these, load `ROUTING.md` at session start.

The privacy check on commit messages recognises email addresses, phone numbers and IBANs, and two Danish formats: CPR numbers and +45 phone numbers. A personal term list of your own names and numbers is optional (`knowledge/flow/privacy-setup.md`).

---

## Making your own copy

1. **Make your own copy with "Use this template",** not a fork. On GitHub, choose your own account and set it to **Private**. A fork of this public repository would be public, and GitHub does not let a fork be made private (`knowledge/flow/first-run.md` §3).
2. **Open an AI session in your copy and say "set up my copy".** The session walks you through the rest in plain language and does the file work: it removes `TEMPLATE.md`, checks your commit identity, records your own consent for it to push, starts the system record fresh and sets up template updates (`knowledge/flow/first-run.md`).
3. **Then add your own subject areas and projects.** The session can guide this too, or see `ROUTING.md`'s Quick Task Guide, "This is a fresh fork…".

The full list of setup steps, for doing it by hand: [Architecture.md](Architecture.md) §6. The full file structure: [Architecture.md](Architecture.md) §2. Optional patterns, each with its own guide: a separate companion repository for large amounts of other people's sensitive material (`knowledge/flow/restricted-tier.md`), and combining two copies in one session (`knowledge/flow/repo-mixing.md`).

For domain authoring standards: see [knowledge/domains/authoring-guidelines.md](knowledge/domains/authoring-guidelines.md).

---

## Licence

Copyright (c) 2026 Nikolaj Boe

The code (`scripts/`, `.githooks/`, `.claude/hooks/`, `.github/workflows/`) is under the Clear BSD License; everything else, including all the documentation, is under Creative Commons Attribution 4.0 International. Neither grants patent rights. Details, and what this means for your own copy, are in [LICENSE](LICENSE); the full texts are in `LICENSES/`.

Keeping a copy private owes nothing. When you share ctxarx or a work based on it, credit it with this line, a link to where you got it, and a note if you changed it:

```
ctxarx by Nikolaj Boe, licensed under CC BY 4.0 (documentation) and the Clear BSD License (code)
```

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | Folder diagram: `incoming/` is git-ignored. |
| 1.2 | 2026-10-27 | A fork's name is its owner's choice; the setup steps no longer prescribe one. |
| 1.3 | 2026-12-14 | Setup step 2 and the folder diagram: `AGENTS.md` is every AI tool's entry point. |
| 1.4 | 2026-12-21 | Setup: make a private copy with Use this template, then the guided first run; the full list points to `Architecture.md` §6, ending the stale copy-`example-domain/` step. |
| 1.5 | 2026-12-22 | For a public audience: header, status, what it needs, a copy made with Use this template since a fork would be public, the licence and credit line; the folder diagram replaced by a pointer to `Architecture.md` §2. |
