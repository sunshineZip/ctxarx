# Upstream Template Sync

Version 1.1 | 2026-10-27 | Production

---

## Document Purpose

How a fork of this template checks whether the upstream template (the repository the fork was created from) has changed, how to bring the fork's system-layer files up to date when it has, and how a fork reports a template-level finding back without ever writing to the upstream repo directly. Only relevant to forks — this file has no effect in the template itself, which has no upstream of its own.

---

> **Routing check:** This file governs opportunistic system-layer housekeeping, not routine work. Do not act on it outside a System project session with explicit human confirmation, same as any other structural change.

> **Edit guard:** Changes to this file are system-layer work. Route to `projects/system/` and record the change in `session-log.md` before editing.

---

## Index

1. [Why This Exists](#1-why-this-exists)
2. [The Sync Marker](#2-the-sync-marker)
3. [Tracked Paths](#3-tracked-paths)
4. [Check Procedure](#4-check-procedure)
5. [Apply Procedure](#5-apply-procedure)
6. [When to Run This](#6-when-to-run-this)
7. [Downstream Feedback: Reporting Template-Level Findings](#7-downstream-feedback-reporting-template-level-findings)
8. [Version History](#version-history)

---

## 1. Why This Exists

A fork customises this template's domains, projects, and — over time — some of its system-layer files too (a fork's `ROUTING.md` grows real routing rows; `Architecture.md` sometimes gains fork-specific sections). Meanwhile the upstream template keeps evolving its own conventions. Nothing currently tells a fork *that* the upstream has moved, or *what* changed — the only way to find out has been an ad-hoc conversation re-deriving it from scratch each time.

This file defines a lightweight, repeatable way to check, and a careful way to apply what's found — without assuming the fork's copy of any given file still matches the upstream baseline it started from.

---

## 2. The Sync Marker

Each fork records its sync state in a **System Maintenance Pass** section of its own `projects/system/TODO.md`:

```
## System Maintenance Pass

**Upstream Template Sync**
- Upstream: <the template repository's URL, e.g. https://github.com/OWNER/REPO>
- Last synced commit: <SHA>
- Last synced date: YYYY-MM-DD
```

This is the only state the mechanism depends on. It lives in the fork's own repo (not in any session's local environment) specifically because sessions here are ephemeral — nothing set up locally survives between them, so anything this depends on has to be committed.

The reverse-direction counterpart to this marker — findings flowing back up to the template instead of changes flowing down from it — lives in its own file, `projects/system/upstream-feedback.md`, not in this section. See §7.

---

## 3. Tracked Paths

Only these paths count as template content. A sync — check or apply — never touches anything else.

**Tracked:**
- `ROUTING.md`
- `CLAUDE.md`
- `Architecture.md`
- `MarkdownConventions.md`
- `README.md`
- `.github/copilot-instructions.md`
- `.github/workflows/privacy-check.yml` — the GitHub Action running the git metadata checks; it reads a fork's term list from the repository secret `PRIVACY_TERMS`, and once there are terms it needs the secret `PRIVACY_HMAC_KEY` and fails without it. **The first sync that brings in the privacy check** is finished by `knowledge/flow/privacy-setup.md` §5, in the fork
- `knowledge/domains/authoring-guidelines.md`
- `knowledge/flow/*`
- `scripts/*`
- `.claude/*`
- `.githooks/*`
- `.gitignore` — usually hand-fitted, since a fork adds its own lines. **The sync that brings in the `incoming/` ignore rule** (`Architecture.md` §2) is preceded by triaging every file in the fork's own `incoming/`: the rule hides new files from git but leaves already-tracked ones tracked, and leaves their history in place

**Never touched by a sync** (fork-owned content):
- `TEMPLATE.md` (marks the template itself; a fork deletes it when it is created, and a sync must never bring it back, or the template's no-personal-content rule would apply in the fork)
- `.privacy/*` (a fork's own committed term list, if it keeps one there rather than outside every repository as `Architecture.md` §6 recommends; the template ships only an empty list, so that it stays free of any owner's terms)
- `knowledge/domains/[name]/*` (every domain's own knowledge)
- `knowledge/domains/index.md` (the fork's own domain registry)
- `projects/[name]/*` except `_template` (every project's own work)
- `library/*` (the fork's own reference-work registry and files)

`README.md` and `Architecture.md` are the two most likely to need real adaptation rather than a clean apply — both routinely carry fork-specific narrative (a fork's `README.md` describes its own purpose, and a fork's `Architecture.md` can gain sections the upstream copy doesn't have). Expect to hand-fit those two; expect `ROUTING.md`, `authoring-guidelines.md`, `MarkdownConventions.md`, and `scripts/validate.ps1` to apply more often cleanly, but confirm rather than assume for all of them — see §5.

---

## 4. Check Procedure

Read-only. Produces a report; changes nothing.

1. Read the fork's own sync marker (§2) for the last-synced commit SHA.
2. Query the upstream repo named in the sync marker for commits since that SHA — via the GitHub tools available in-session (e.g. list commits, then inspect each one's changed files), not a local `git remote`, since nothing local persists between sessions here.
3. Filter to commits that touched at least one tracked path (§3). Discard the rest — a commit that only touched `knowledge/domains/example-domain/` or a project file is not template drift.
4. For each remaining commit, note which tracked files it touched and read the corresponding entry in upstream's own `projects/system/session-log.md` for the rationale — that log is the source of intent; this file does not duplicate it.
5. Report to the human: which tracked files have upstream changes since the last sync, and a one-line summary of each, sourced from the session-log entries found in step 4. Stop here. Do not proceed to §5 without explicit confirmation.

---

## 5. Apply Procedure

Only after a human has reviewed the check's findings and said to proceed. This is system-layer work — Plan-first rule applies, same as any other structural change.

1. For each affected tracked file, fetch **the fork's actual current content** and diff it against the pre-change upstream version (not against assumptions about what the fork "should" contain — a fork's copy may have already diverged).
2. Where the fork's copy is unchanged from the upstream baseline, the upstream diff applies directly.
3. Where the fork's copy has diverged, hand-fit the same conceptual change into the fork's actual current text — do not overwrite fork-specific content to force a clean apply.
4. Enumerate the fork's real folders (`knowledge/domains/*`, `projects/*`) programmatically when a change needs retrofitting across many files, rather than relying on memory of what exists — the fork has very likely grown since it was last checked.
5. Run `scripts/validate.ps1` locally against the modified state before pushing.
6. Push, then re-verify against a fresh clone.
7. Log the sync as its own turn in the fork's `projects/system/session-log.md`, and update the sync marker (§2) to the new last-synced commit SHA and today's date.

---

## 6. When to Run This

Opportunistically, not on a schedule — the same discipline as the domain-level Maintenance Pass (`knowledge/domains/authoring-guidelines.md` §8): "on request, or when things have visibly diverged," not a recurring automated job. A session working in the System project with spare capacity, or asked to "tidy up," should glance at the sync marker in `projects/system/TODO.md` and run the check (§4) if it looks stale. See that file's own maintenance note for exactly where this is surfaced. For what "opportunistically" costs when every mechanism says it, see `Architecture.md` §7.

---

## 7. Downstream Feedback: Reporting Template-Level Findings

A fork inevitably finds bugs or gaps in what it inherited from the template — not fork-specific mistakes, but something that would affect any fork built the same way. This section defines how that reporting happens, deliberately, rather than depending on the human happening to carry it over by hand each time.

**A fork session never writes directly to the upstream template repo, even when it has repo access to it in-session.** The human who runs the template is the sole gatekeeper for what lands there — a finding this session identified itself gets the same review a human-submitted one would get. Writing it in directly just because access happens to be available is exactly the kind of unreviewed cross-boundary action this whole architecture exists to prevent.

**Recognizing a finding as upstream-worthy, not fork-local:** ask whether the issue is a property of the template's own logic or structure — a check that misparses any file of a given shape, a documented convention with a real gap — rather than something specific to this fork's own customizations. If genuinely unsure, treat it as fork-local. A false negative here just waits for the next deliberate review; a false positive spends a human's time relaying something upstream that turns out not to generalize.

**Raising it:** the same confirm-before-writing gate as any other flag (`knowledge/flow/operating-principles.md` §5, "Upstream feedback flags") — surface it as a one-line question in the next CHECKPOINT turn, wait for the human to confirm it's worth capturing, only then write the full `[FLAG FOR UPSTREAM]` block and the log entry below.

**Where it lands:** its own file, `projects/system/upstream-feedback.md`, in the fork. Create it the first time a finding is actually confirmed — do not pre-create it speculatively, the same way `repo-mixing.md` §9's mixing log is only created once that procedure produces its first durable write. A fork that never files a finding never grows the file.

Give it the standard header block (`MarkdownConventions.md` §1), a Document Purpose, and its own copy of the lifecycle and entry rules below, so the file explains itself to a session that opens it cold. Add a one-line pointer to it from `projects/system/TODO.md`'s System Maintenance Pass section (§2), next to the sync marker, so the two halves of this mechanism stay findable from one place. Because that copy is a copy, a fork that already has the file should refresh it when this section changes — an upstream sync that updates §7 and leaves the fork's embedded copy stale gives that fork two different sets of rules.

The log is a file of its own rather than a section of `projects/system/TODO.md`, for two reasons that get *worse* the better the mechanism works:

- **Inside another file it is invisible to the repo's navigation.** A `**bold paragraph**` would be the only parent of a growing list of `###` entries, so it would appear in no heading scan, no section listing and no table of contents — while its entries showed up as top-level-looking headings in a task file, with nothing explaining what they were.
- **It outgrows its host.** Every accepted finding appends 15–30 lines of self-contained prose, necessarily so, since each entry must be a ready-to-paste prompt. Inside `TODO.md`, the entries soon fill most of the file, and a session routed to the System project to check a task loads a mostly irrelevant file.

Entry format:

```
### [Short, scannable title]

Status: Open
Raised: YYYY-MM-DD (Turn N, [project name])

[Self-contained text, written as if addressed to a session working in
the template with no memory of this fork's conversation:
which fork this came from and why, the finding itself, a concrete proposed
fix if one exists, and explicit instructions for what that session should
do — apply/test/log, per its own system-layer discipline.]
```

Write the bracketed body as a ready-to-paste prompt, not a note that needs translating later. The first real entries that reached the template this way worked specifically because they were self-contained enough to act on directly, with no back-and-forth needed to reconstruct context — model new entries on that shape.

**Lifecycle:** three states, and an entry is never deleted.

| Status | Set when | Set by |
|---|---|---|
| `Open` | The finding is confirmed and written down | The session that raises it |
| `Relayed` | The human pastes the prompt block into a session working upstream | The human, or a session told that it happened |
| `Landed: YYYY-MM-DD (commit)` | A Check Procedure run (§4) finds the upstream commit resolving it | The session running that check |

Reconcile the log *during* the Check Procedure rather than as a separate task afterwards — §4 is already looking at exactly the upstream commits needed to do it.

**A status left at `Open` after the work has landed is not a harmless omission. It is a false statement about what is outstanding**, and the cost is paid by whoever reads the log next. A session working upstream can spend a turn establishing whether an entry was already implemented while the fork's log still reads `Open`. `Relayed` is likewise not only for the human's own tracking: a session reads this file too, and acts on what it finds.

**Do not delete a landed entry.** This log is the only place in the fork where the reasoning behind a finding lives; the upstream repo keeps its own account, but a fork cannot see that without going to look. A deleted entry makes "was this ever raised?" unanswerable without git archaeology, and a finding that looks unraised gets raised again. Same instinct `MarkdownConventions.md` §2 applies to Version History: records are relocated, never removed. If the file becomes unwieldy, move landed entries to a `## Landed` section at the end rather than out of the file.

Don't re-relay an entry still marked `Relayed` without checking with the human first — it may already be handled.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | §3: `.gitignore` is a tracked path, so the `incoming/` ignore rule reaches forks, with the triage a fork does first. |
