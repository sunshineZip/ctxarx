# Markdown Conventions

Version 1.5 | 2026-12-14 | Production

---

## Document Purpose

Baseline markdown authoring standard for all files in this context architecture. Applies to every file regardless of type — conceptual documents, knowledge bases, project session logs, outputs. Both humans and the LLM are expected to follow these conventions when creating or editing any file.

Document-type-specific rules (e.g. for domain knowledge documents) build on top of this baseline and do not override it.

Which of these rules are mechanically enforced and which are honour-system: `knowledge/flow/convention-enforcement.md`. Check there before assuming a rule stated here is being checked — several were not, for months. When adding a rule to this file, add its row there in the same change.

> **Routing check:** This file defines formatting standards. If you have not read `ROUTING.md` and completed all four Route steps, do that first before making any file changes.

---

## Index

1. [File Header](#1-file-header)
2. [Versioning](#2-versioning)
3. [Structure and Hierarchy](#3-structure-and-hierarchy)
4. [Formatting Rules](#4-formatting-rules)
5. [Tables](#5-tables)
6. [Code Blocks](#6-code-blocks)
7. [Links and References](#7-links-and-references)
8. [Validity and Confidence Signals](#8-validity-and-confidence-signals)
9. [Writing Style](#9-writing-style)
10. [Project TODO Discipline](#10-project-todo-discipline)
11. [Version History](#11-version-history)

---

## 1. File Header

Every markdown file opens with this block:

```
# [Document Title]

Version [X.Y] | [YYYY-MM-DD] | [Status]

---

## Document Purpose

[One or two sentences: what this document is, who it belongs to or serves, and what it covers.]
```

*(For domain and project files, see also §1 "Retirement" below for the additional blockquote a `Retired` status requires.)*

### Header fields

| Field | Rule |
|---|---|
| Title | Matches the filename (without extension and folder path). Use title case. |
| Version | See §2. |
| Date | ISO 8601 (`YYYY-MM-DD`) — date of the last edit, not creation. |
| Status | `Draft`, `Review Pending`, `Production`, or `Retired`. **Project `TODO.md` files use `Active` or `Retired` instead** — a separate, intentional vocabulary that `scripts/validate.ps1` depends on to distinguish active from retired projects. Both vocabularies are checked. |

### Document Purpose rule

State what the document is and what it covers. Do not restate information the reader can infer from the title. One to two sentences is correct length — if it needs more, the document scope may be too broad.

### Frontmatter

Domain and project instance files additionally open with a YAML frontmatter block, before everything else in the file — including the `#` title and any blockquote that precedes it. This is the one exception to "the file opens with the header block above": frontmatter comes first, the standard header block follows immediately after it.

| File | Frontmatter |
|---|---|
| `knowledge/domains/[name]/description.md`, `knowledge.md` | `type: domain` · `domain: [name]` |
| `knowledge/domains/[name]/sources/manifest.md` | `type: source-manifest` · `domain: [name]` |
| `projects/[name]/TODO.md`, `session-log.md` | `type: project` · `project: [name]` |

```
---
type: domain
domain: example-domain
---
```

The slug field (`domain:` or `project:`) is a checksum, not narrative content — it must match the parent folder name exactly, and `scripts/validate.ps1` checks this. **Never add a `status` or `version` field here**: that information already lives in the header block's "Version | Date | Status" line above. Restating it in frontmatter creates two sources of truth for the same fact — the same own-vs-reference problem `knowledge/domains/authoring-guidelines.md` §4 exists to prevent within a single document, just spanning two locations in the same file instead of two sections.

Root, flow, and registry files (`ROUTING.md`, `Architecture.md`, `knowledge/flow/*.md`, `knowledge/domains/index.md`, `library/reference-index.md`) do not use frontmatter — each is a singleton, not part of a queryable collection of same-shaped files, so frontmatter adds no value there.

### Retirement

A domain or project that has become permanently irrelevant is retired, not deleted — the record stays in the repo for history, just excluded from default routing. This is the default outcome; hard-deleting files is a separate, explicitly-confirmed action, not part of retirement itself.

| File | On retirement |
|---|---|
| Domain `description.md`, `knowledge.md` | Header Status field (above) → `Retired`. Add a one-line blockquote immediately after Document Purpose, before the Index: `> **Retired:** YYYY-MM-DD — [one-line reason]. Historical reference only; excluded from default routing.` |
| Project `TODO.md`, `session-log.md` | Header Status field → `Retired`. Add the same blockquote alongside the file's existing top-of-file blockquotes (Routing check, Push policy, or similar). |

Retiring is a structural change, not a content edit — it requires explicit human confirmation and routes through `projects/system/` like adding a domain or project does (`ROUTING.md` Hard Constraints). See `knowledge/domains/index.md` § Retiring a Domain and `ROUTING.md` Quick Task Guide for the full procedure.

---

## 2. Versioning

### Version number semantics

| Increment | When to use |
|---|---|
| Minor (`X.Y → X.Y+1`) | Added content, corrected a fact, updated a reference, added a table row |
| Major (`X.Y → X+1.0`) | Restructured the document, replaced a major section, scope changed significantly |

Start all documents at `1.0`.

### On every edit

1. Update the version number and date in the header line.
2. Append a new row to the Version History table at the bottom of the file — one sentence describing what changed and why, under 300 characters. The detail belongs in the session log.
3. Never delete or overwrite old Version History rows. The full history is preserved regardless of how significantly the document has changed.

### Version History section

Required in every root document (`README.md`, `ROUTING.md`, `Architecture.md`, this file) and every file under `knowledge/` and `library/`. Always the last section.

Project-layer files are the deliberate exception and carry none: `session-log.md` is append-only and already versioned by turn number, and `TODO.md` is a live task list rather than a document with revisions. `AGENTS.md`, `CLAUDE.md` and `.github/copilot-instructions.md` (entry points) and anything in `incoming/` (a transient landing zone) are likewise out of scope. `scripts/validate.ps1` enforces exactly this scope — a file that requires the section and omits it is now warned about rather than silently skipped, which is how a domain document in a fork lost its Version History entirely without anything noticing.

Format:

```
## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | YYYY-MM-DD | Initial creation. [Brief description of what the file contained at creation.] |
| 1.1 | YYYY-MM-DD | [What changed and why.] |
```

### Version History archival

"Never delete" and "never grow without limit" are both right, and for a handful of files they conflict. A few singleton documents are loaded on nearly every session — `ROUTING.md` at Step 1, `knowledge/domains/index.md` at Step 4 — and their changelog is paid for on every one of those loads while telling a live session nothing about how to behave. In a long-lived repository, history can come to fill a sizeable share of both.

So rows may be **moved, never removed**. Once a live table exceeds **20 rows**, or for a file below exceeds the size trigger, the oldest rows may be relocated verbatim into a paired `<basename>-history.md` in the same directory — `ROUTING-history.md` beside `ROUTING.md` — until the table is back under both, keeping at least the latest five. Leave a pointer line where they were:

> Earlier history archived in `ROUTING-history.md`.

The archive file carries a `## Version History` section holding the moved rows, and deliberately **no** `Version X.Y | Date | Status` header line: a pure archive has no meaningful version of its own, and a header there would trip the header-versus-latest-row check for no reason.

The append-only rule is not weakened by this, because what must stay append-only is the archive and the live table **read together**. `scripts/validate.ps1` enforces exactly that: when a live table shrinks it looks for the paired file and accepts the change only if archive-plus-live still reconstructs everything that was there at the last commit. A genuine deletion, or an edit to an archived row, fails that test and errors as before.

**The size trigger, and the one warning.** For the files nearly every session loads — `ROUTING.md`, `knowledge/domains/index.md`, `knowledge/flow/operating-principles.md` and `knowledge/flow/turn-protocol.md` — `scripts/validate.ps1` warns once the live Version History passes **6,000 characters**, or **25% of the file** when it is over 2,000 characters. It is one warning per file, it names the archive, and moving rows clears it. Size rather than rows is the trigger because rows vary: twenty prose rows can run past 10,000 characters. Rows over 300 characters are counted only inside that warning, so the row guidance never fires on its own. No other file is warned about: a long table in a file loaded only on demand costs nothing until it is needed.

Two things that follow, and are easy to get wrong:
- **Outside the size trigger, 20 rows is a threshold for permission, not an instruction.** Nothing warns at 20 — a file sitting at 30 short rows is not in violation of anything.
- **The live table then starts mid-sequence**, at 1.15 rather than 1.0. That is correct, and the start-at-1.0 check already tolerates it: it warns only on a first row *below* 1.0.

---

## 3. Structure and Hierarchy

- Use `#` for the document title only — one per file.
- Use `##` for top-level sections.
- Use `###` for sub-sections.
- Do not skip levels (e.g. do not jump from `##` to `####`).
- Name sections after the **knowledge domain or content type** they contain, not after the workflow step or phase where they are used.
- Use an `## Index` section with anchor links in any document longer than four sections. Place it immediately after Document Purpose.
- **Exception:** `knowledge/domains/[name]/description.md` carries no Index regardless of section count. It is capped at roughly one page and loaded whole on every request matched to its domain (see its own Brevity constraint), so an Index would add load cost on every session while helping none of them. Every other document over four sections needs one.

### When to use each content type

| Content type | Use when |
|---|---|
| Table | Structured facts with clear column relationships: mappings, requirements, inventories, status tracking |
| Bulleted list | Unordered items or short procedural steps where sequence doesn't matter |
| Numbered list | Ordered steps where sequence matters |
| Prose | Framing, rationale, and caveats only — not for restating facts that fit in a table or list |

Lead sections with the most operationally relevant information. Reserve prose for the edges — context that doesn't fit a structured format.

---

## 4. Formatting Rules

### No backslash escapes

Default: do not write `\#`, `\*`, `\_`, `\-`, `\&`, `\[`, `\]`, `` \` ``. Write the literal character directly. A backslash before a character that did not need escaping renders as a literal backslash in most markdown renderers and corrupts the document.

Two exceptions are real, and both appear in this repo's own shipped files:

1. **A literal pipe inside a table cell must be escaped.** Required, not optional: an unescaped pipe ends the cell, so the row silently loses columns and the table misrenders. GitHub-flavoured markdown specifies escaping as the only way to put a pipe in a cell — including inside a code span, where the table parser consumes the backslash rather than rendering it. This applies to *this* table-heavy convention document as much as to any domain document.
2. **A backslash inside an inline code span or fenced block is literal content, not an escape.** The rationale above does not apply to it. This covers Windows paths (`.\scripts\commit-push.ps1` appears in `ROUTING.md`, `.github/copilot-instructions.md`, `knowledge/flow/turn-protocol.md` and `projects/system/TODO.md`), UNC paths such as `\\server\share\path`, and regular expressions.

Outside those two cases the default holds: write the character directly.

### No blank lines between list items (unless intentional paragraph breaks)

A blank line between list items promotes them to block-level paragraphs in most renderers, which is rarely the intended behaviour. Keep list items directly adjacent unless each item genuinely requires paragraph-level separation.

### No HTML entities

Do not use `&#x20;`, `&nbsp;`, `&amp;`, or similar HTML entities. Use the literal character or a standard unicode character.

### Bold and italics

- Use `**bold**` for terms being defined, critical warnings, or field labels.
- Use `*italics*` sparingly — for emphasis within a sentence, or for titles of external documents.
- Do not use bold to make prose easier to skim. If a section needs bolding to be readable, restructure it into a table or list.

---

## 5. Tables

- No blank lines between table rows. A blank line inside a markdown table breaks rendering — every row must immediately follow the previous one.
- Never leave a table cell blank — use `N/A` or `TBC`.
- One topic per table. Do not merge unrelated rows into the same table just because they share a column structure.
- Table headers should be short (one to three words). Explanatory text belongs in a preceding sentence, not in the header row.

### Standard column patterns for common table types

| Table type | Columns |
|---|---|
| Artifact → purpose | Item / Description / Notes |
| Requirement mapping | Element / Standard / Notes |
| Context → applicability | Context / Applicability |
| Issue inventory | Item / Issue / Required Action |
| Status tracking | # / Item / Status / Action + Owner |
| Signal reference | Signal / Meaning / When used |

---

## 6. Code Blocks

- Use fenced code blocks (triple backtick) for all code, file paths, command-line instructions, and structured text that must be reproduced exactly.
- Specify a language hint where helpful: ` ```sql `, ` ```powershell `, ` ```xml `.
- Do not use inline code (single backtick) for prose emphasis — reserve it for literal values, file names, and short code references.

---

## 7. Links and References

- Use relative links for internal file references: `[Architecture.md](Architecture.md)`, `[description.md](knowledge/domains/example-domain/description.md)`.
- Encode spaces as `%20` in link targets: `[My File](My%20File.md)`.
- Do not use absolute paths for internal files — relative paths survive repo moves and forks.
- A section reference (`§4`) names the file it points into, unless it points into the file it is written in: `` `turn-protocol.md` §4 ``. `scripts/validate.ps1` warns when one does not resolve to a numbered section, reading the file named in the 140 characters before it.

### When something is renamed

When a repository, folder, domain, project or file is renamed, its references fall into two kinds, and they are treated differently:

- **Pointers take the new name.** A link, a path, a routing row, a load instruction, an Index entry: anything a reader follows to get somewhere.
- **Records keep the old name.** Session-log turns, Version History rows, source manifests, provenance notes, finished work orders, dated captures: anything that says what happened, under the name it had then. Changing them would break the append-only rule for session logs and for Version History (§2), and make the record say something that was not true at the time.

Search the whole repository for the old name, and sort each hit into one kind or the other. Name-only edits to the knowledge layer still need the human's approval; one request can cover all of them, rather than a flag per file. `scripts/validate.ps1` catches a broken relative link, but not a stale repository or folder name in prose, so the search is the check.

---

## 8. Validity and Confidence Signals

Use these inline signals to flag the reliability of specific claims:

| Signal | Meaning |
|---|---|
| `[VERIFIED: source]` | Confirmed against a named primary source |
| `[UNVERIFIED]` | Not yet confirmed — treat as hypothesis |
| `[CONTRADICTS: source]` | Conflicts with another documented fact — do not resolve without human review |
| `[OUTDATED: date]` | Known to be stale as of the given date |
| `[TIME-SENSITIVE: source type]` | Sourced from third-party/public material (pricing page, vendor docs, FAQ) that can change without notice — re-verify before relying on it for a decision |
| `[SENSITIVE]` | Handle with care if this document is ever shared, quoted, or copied elsewhere |

Place signals immediately after the claim they qualify, in square brackets. The first four signals describe a claim's current confidence state and are mutually exclusive. `[TIME-SENSITIVE]` and `[SENSITIVE]` describe a different axis and can stack with any of the four — a claim can be both `[VERIFIED: source]` and `[TIME-SENSITIVE: source type]` at once.

`[SENSITIVE]` documents a decision already made about content that has already been written — it is not the mechanism that decides whether the content should have been written down at all. That decision point is a Hard Constraint in `ROUTING.md`: pause and ask before writing a secret, credential, or third-party confidential detail into any tracked file, regardless of whether it ends up tagged.

### Where a `[SENSITIVE]` claim may sit

**A `[SENSITIVE]` claim belongs in a named section, never in a section the loading hierarchy reads by default.** `ROUTING.md` Step 4 Level 3 loads a domain's Executive Summary on nearly every query that touches that domain, without opening a single numbered section. A tagged claim placed there is therefore loaded by default, in sessions that had no reason to ask for it — and the care the tag exists to prompt never gets a chance to happen. The same applies to any Quick Reference, At a Glance, or similar always-loaded section a fork adds.

Those sections may name the mechanism and point at the section holding the detail. "Recovery procedure is covered in §9" is routing information and belongs in an Executive Summary; the recovery codes do not.

This matters most at the moment content leaves the repo. An extract, a shared summary, or a cross-fork pull built from "just the Executive Summary" is a natural request, and if severe material is sitting there it travels without anyone deciding that it should — see `knowledge/flow/repo-mixing.md` §7 for the cross-fork case.

**Carve-out — a domain that is sensitive throughout.** Some domains have no ordinary part to summarise. Applying the rule literally would force an Executive Summary that says nothing useful, which defeats the routing purpose Level 3 exists for. Such a domain records `Sensitive throughout: yes` in its `description.md` `## Declarations` section — a registered set of standing per-domain decisions, defined in `knowledge/domains/authoring-guidelines.md` §3 — and is then exempt from the per-section rule: its whole file is treated as tagged. The declaration goes there rather than per claim because `description.md` loads at Level 1, ahead of the Executive Summary — so a session sees the declaration before it sees anything it governs. An absent declaration means the domain is not exempt, not that nobody checked.

**This rule cannot be checked mechanically, and that is a finding rather than an omission.** The typical failure carries no tag at all: a domain that classifies sensitivity per *section*, in its own local legend, produces a copy in its Executive Summary that is untagged by construction, and no scan for the tag can see it. Section-level classification is the deeper error — `knowledge/domains/authoring-guidelines.md` §6 requires signals at the claim level precisely so that a claim carries its own handling rules wherever it is later copied to.

---

## 9. Writing Style

- Write for the LLM reader first, human reader second. Precision matters more than readability.
- Use active voice. Avoid hedging language ("might", "could potentially") unless genuinely uncertain.
- State what is true, not what is expected or assumed to be true.
- One idea per sentence. One topic per paragraph.
- Avoid filler phrases: "it is worth noting that", "as mentioned above", "in order to".

---

## 10. Project TODO Discipline

A project's `TODO.md` is a live task list, rewritten in place and exempt from Version History (§2). Two rules keep that from costing what the exemption saves.

- **A `Done` entry is one line:** what was done, the date, and the `session-log.md` turn that records it. The session log is the record of what happened (`knowledge/flow/operating-principles.md` §1); a narrative in `Done` duplicates it every time the file is read, and it only grows. Compact older entries when convenient, not in a sweep.
- **Open items are checkbox items, and a ticked item moves to `## Done`.** Inside a `###` group of related items under `## Open`, a ticked item may stay while the group still has open ones; a ticked item in no group, or a group whose items are all ticked, moves to `## Done`, one line each. An item written as a heading has no checkbox, so nothing can tell whether it is done. `scripts/validate.ps1` warns on each case, top-level items only: a ticked sub-step under an open item is progress.
- **An open item's question form is load-bearing.** Adding detail, prices, links or findings to an open item needs no permission. Narrowing its question does: "whether" into "which", "if" into "when", dropping a listed option, or restating a choice as a decision. Because the file keeps no change record, a narrowed question otherwise becomes a settled premise with nothing to show it was ever open. Ask the human in the same turn; `knowledge/flow/turn-protocol.md` §4 says when to stop.

---

## 11. Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | §2: a size trigger and one warning for the Version History of the files nearly every session loads, archival permitted until back under it, and rows kept under 300 characters. |
| 1.2 | 2026-12-14 | New §10 Project TODO Discipline: one-line `Done` entries, and an open item's question is not narrowed without the human. Version History is now §11. |
| 1.3 | 2026-12-14 | §10: open items are checkboxes and ticked ones move to `## Done`, with the group exception. §7: a section reference names its file. Both checked by the validator. |
| 1.4 | 2026-12-14 | §7: when something is renamed, pointers take the new name and records keep the old. |
| 1.5 | 2026-12-14 | §2: `AGENTS.md` is an entry point, out of scope for Version History like `CLAUDE.md`. |
