# Upstream Template Sync

Version 1.7 | 2026-12-22 | Production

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
- Last synced date: YYYY-MM-DD
- Baseline: projects/system/upstream-baseline.txt
- Last synced commit: <SHA> (optional; valid only until the upstream's history is next rewritten)
```

**The baseline is what the sync depends on**, not the commit. `projects/system/upstream-baseline.txt` holds one line per tracked file (§3) as it stood upstream when last synced: its git blob hash, a space, and its path.

```
3f2a…c41e ROUTING.md
9b07…e2d0 scripts/validate.ps1
```

A blob hash is computed from a file's contents alone, so it survives anything that replaces the upstream's history: a rewrite, a squash, or the template being published again as a new repository. A commit hash survives none of those, and a turn number in the upstream's session log does not survive a reset of that log. Without a baseline, "changed on both sides" cannot be told from "changed upstream only", so every differing file has to be hand-fitted (§4).

Take the hashes from git's stored content, not from a working tree: in a clone of the upstream at the synced state, `git ls-tree -r HEAD -- <tracked paths>` lists them, and its third and fourth fields are the line. Through the GitHub tools, the `sha` the contents API returns for a file is the same hash. A working-tree file on a machine that converts line endings hashes differently.

Both files live in the fork's own repo (not in any session's local environment) because sessions here are ephemeral — nothing set up locally survives between them, so anything this depends on has to be committed.

**When the upstream moves.** If the template is published again under a new URL, or its history is replaced, update the `Upstream` line, drop or replace the `Last synced commit` line, and note the change, with the old URL, in the fork's `projects/system/session-log.md`. The baseline stays valid, because it names contents.

**The first sync from a new upstream**, or any sync without a baseline, has nothing to classify against. If the old upstream can still be read at the old marker commit, build the baseline from it first (`git ls-tree -r <old SHA>`) and sync as normal. Otherwise compare every tracked file in full, treat each one that differs as changed on both sides (§4, step 4), and adopt the current upstream as the baseline only once that comparison is finished and applied.

The reverse-direction counterpart to this marker — findings flowing back up to the template instead of changes flowing down from it — lives in its own file, `projects/system/upstream-feedback.md`, not in this section. See §7.

---

## 3. Tracked Paths

Only these paths count as template content. A sync — check or apply — never touches anything else.

**Tracked:**
- `ROUTING.md`
- `AGENTS.md` — the entry point for every AI tool. **The first sync that brings it** to a fork that already keeps its own `AGENTS.md` is hand-fitted: merge the template's instructions into the fork's file rather than replacing it, then make the fork's `CLAUDE.md` import it
- `CLAUDE.md`
- `Architecture.md`
- `MarkdownConventions.md`
- `README.md`
- `.github/copilot-instructions.md`
- `.github/workflows/privacy-check.yml` — the GitHub Action running the git metadata checks; it reads a fork's term list from the repository secret `PRIVACY_TERMS`, and once there are terms it needs the secret `PRIVACY_HMAC_KEY` and fails without it. **The first sync that brings in the privacy check** is finished by `knowledge/flow/privacy-setup.md` §5, in the fork
- `knowledge/domains/authoring-guidelines.md`
- `knowledge/domains/_template/*` — the skeleton a new domain is copied from
- `projects/_template/*` — the skeleton a new project is copied from
- `knowledge/flow/*`
- `scripts/*`
- `.claude/*`
- `.githooks/*`
- `.gitignore` — usually hand-fitted, since a fork adds its own lines. **The sync that brings in the `incoming/` ignore rule** (`Architecture.md` §2) is preceded by triaging every file in the fork's own `incoming/`: the rule hides new files from git but leaves already-tracked ones tracked, and leaves their history in place
- `.gitattributes` — the line-ending rules; the hooks need its two LF lines. Usually hand-fitted, like `.gitignore`. **The first sync that brings it** follows `knowledge/flow/privacy-setup.md` §5, since its `* text=auto` renormalizes every text file a fork committed with CRLF
- `<basename>-history.md` beside any file above — the Version History rows archived out of it (`MarkdownConventions.md` §2). It travels with its file: a live table synced without its archive loses the rows moved there

**Never touched by a sync** (fork-owned content):
- `TEMPLATE.md` (marks the template itself; a fork deletes it when it is created, and a sync must never bring it back, or the template's no-personal-content rule would apply in the fork)
- `LICENSE` and `LICENSES/*` (a copy keeps the licence it was made under, with its copyright holder; what the copy's owner adds is theirs to license. A later change to the template's licence applies to later copies, not existing ones)
- `.privacy/*` (a fork's own committed term list, if it keeps one there rather than outside every repository as `Architecture.md` §6 recommends; the template ships only an empty list, so that it stays free of any owner's terms)
- `knowledge/domains/[name]/*` except `_template` (every domain's own knowledge)
- `knowledge/domains/index.md` (the fork's own domain registry)
- `projects/[name]/*` except `_template` (every project's own work)
- `library/*` (the fork's own reference-work registry and files)

`README.md` and `Architecture.md` are the two most likely to need real adaptation rather than a clean apply — both routinely carry fork-specific narrative (a fork's `README.md` describes its own purpose, and a fork's `Architecture.md` can gain sections the upstream copy doesn't have). Expect to hand-fit those two; expect `ROUTING.md`, `authoring-guidelines.md`, `MarkdownConventions.md`, and `scripts/validate.ps1` to apply more often cleanly, but confirm rather than assume for all of them — see §5.

---

## 4. Check Procedure

Read-only. Produces a report; changes nothing. It compares contents, so it works whatever has happened to the upstream's history since the last sync.

1. Read the fork's sync marker and baseline (§2).
2. List every tracked file (§3) in three versions, each as a blob hash: the **fork's** now (`git ls-files -s -- <tracked paths>` in the fork), the **baseline**, and the **upstream's** now (a read-only clone of the upstream in a scratch folder, or the GitHub tools; nothing local persists between sessions here).
3. Classify each path. Write F, B and U for the three hashes:

   | Kind | Test | Action in §5 |
   |---|---|---|
   | Identical | F = U | None |
   | Upstream only | F = B, U ≠ B | Clean apply: take the upstream's file |
   | Both sides | F ≠ B, U ≠ B, F ≠ U | Hand-fit the upstream change into the fork's text |
   | Fork only | F ≠ B, U = B | None: the fork's own change, kept |
   | New upstream | in U, not in B or F | Add the file |
   | Removed upstream | in B and F, not in U | Ask the human: remove it, or keep it as the fork's own |
   | New to the fork | in F, not in B or U | None |
   | Newly tracked | in F and U, not in B, F ≠ U | Hand-fit, as for both sides: the path became tracked after the baseline was recorded, so which side changed it is unknown |

   With no baseline, B is unknown, so every path where F ≠ U counts as **both sides** (§2, the first sync from a new upstream).
4. For each path that needs action, read the rationale in the upstream's own `projects/system/session-log.md`: the turns dated after the fork's last synced date. That log is the source of intent; this file does not duplicate it. If the upstream's history is continuous and still holds the `Last synced commit`, listing the commits since it is a quick way to find the same turns, but the classification above is what decides.
5. Report to the human: each path that needs action, its kind, and a one-line summary of the change from step 4. Stop here. Do not proceed to §5 without explicit confirmation.

---

## 5. Apply Procedure

Only after a human has reviewed the check's findings and said to proceed. This is system-layer work — Plan-first rule applies, same as any other structural change.

1. **Upstream only:** take the upstream's file as it is. The fork's copy is unchanged since the baseline, so nothing of the fork's is lost.
2. **Both sides, and newly tracked:** hand-fit the same conceptual change into the fork's actual current text — do not overwrite fork-specific content to force a clean apply. Where the upstream still holds the baseline blob (`git cat-file -p <B>` in the clone, or the GitHub blob API), diff it against the upstream's current file to see exactly what changed. After a rebuild it may not, so compare the fork's file with the upstream's directly and read the intent from step 4 of §4.
3. **New upstream:** add the file. **Removed upstream:** do what the human decided.
4. Enumerate the fork's real folders (`knowledge/domains/*`, `projects/*`) programmatically when a change needs retrofitting across many files, rather than relying on memory of what exists — the fork has very likely grown since it was last checked.
5. Run `scripts/validate.ps1` locally against the modified state before pushing.
6. Push, then re-verify against a fresh clone.
7. Log the sync as its own turn in the fork's `projects/system/session-log.md`. Update the sync marker's date, and rewrite the baseline with the upstream's hash (U) for every path synced — the upstream's version, not the fork's result, so that a hand-fitted file next reads as "fork only" rather than as changed upstream. A path whose upstream change was deferred keeps its old baseline line, so the next check offers it again; one declined for good takes U, and the log says why.

### Mechanisms a fork has not adopted

The template describes some mechanisms that only certain forks use, such as external review flags or the restricted tier, sometimes inside a file every session loads. A fork that will not use one may collapse its section to a short pointer, and mark it **directly under the section's heading**:

```
> **Inert in this fork:** <the mechanism>, not adopted (YYYY-MM-DD). Collapsed from the upstream's
> <path> §<n> (<section name>); the full text is there. Adopting it means restoring that text.
```

A fork that already marks a collapsed section with its own blockquote directly under the heading keeps it; the prefix above is what a session searches for, so use it when the marker is next touched.

The marker makes the divergence deliberate, which is what a sync needs to know:
- **The check** (§4) sees the file as changed on both sides, or fork only. That is correct, and not drift.
- **The apply** keeps the section collapsed, whatever the upstream changed in it. A sync never re-expands an inert section on its own: re-expanding is adopting the mechanism, a decision for the human, made in its own turn. Changes elsewhere in the file are hand-fitted as usual; if the upstream renamed or renumbered the section, update the marker's reference.
- **Whole files** a fork does not use, such as `knowledge/flow/restricted-tier.md`, are left as they are. They load only on demand, so they cost nothing, and a sync keeps them current in case the fork adopts them later.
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
| `Landed: YYYY-MM-DD, in <path> §<n> (<section name>)` | A Check Procedure run (§4) finds the fix in the upstream's files | The session running that check |

A `Landed` line points at **where the fix lives in the upstream's files**: a path and a section, such as `Landed: 2026-01-15, in MarkdownConventions.md §2 (Versioning)`. A path and its contents survive a rewritten or rebuilt upstream; a commit hash does not, and neither does a turn number in a session log that is reset with it. Give the section's name as well as its number, so the line still leads somewhere if sections are renumbered. A fix spread over several files names the main one. A commit or turn may follow, marked as valid only until the upstream's next rewrite: `…, commit abc1234 (until the next rewrite)`.

Reconcile the log *during* the Check Procedure rather than as a separate task afterwards — §4 is already reading the upstream files where each fix would land.

**A status left at `Open` after the work has landed is not a harmless omission. It is a false statement about what is outstanding**, and the cost is paid by whoever reads the log next. A session working upstream can spend a turn establishing whether an entry was already implemented while the fork's log still reads `Open`. `Relayed` is likewise not only for the human's own tracking: a session reads this file too, and acts on what it finds.

**Do not delete a landed entry.** This log is the only place in the fork where the reasoning behind a finding lives; the upstream repo keeps its own account, but a fork cannot see that without going to look. A deleted entry makes "was this ever raised?" unanswerable without git archaeology, and a finding that looks unraised gets raised again. Same instinct `MarkdownConventions.md` §2 applies to Version History: records are relocated, never removed. If the file becomes unwieldy, move landed entries to a `## Landed` section at the end rather than out of the file.

Don't re-relay an entry still marked `Relayed` without checking with the human first — it may already be handled.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | §3: `.gitignore` is a tracked path, so the `incoming/` ignore rule reaches forks, with the triage a fork does first. |
| 1.2 | 2026-10-27 | §2, §4, §5: the sync compares contents against a per-file baseline of blob hashes that survives a rewritten or rebuilt upstream, with a classification for every tracked file and the first sync from a new upstream defined. |
| 1.3 | 2026-10-27 | §7: a `Landed` status cites the path and section where the fix lives, which survive a rewrite, with a commit or turn optional. |
| 1.4 | 2026-10-27 | §5: how a fork marks an upstream mechanism it has not adopted as inert, and how a sync treats the collapsed section. |
| 1.5 | 2026-10-28 | §3: the domain and project templates, `.gitattributes` and the Version History archives of tracked files are tracked paths; §4, §5: a newly tracked path a fork already holds is hand-fitted. |
| 1.6 | 2026-12-14 | §3: `AGENTS.md` is a tracked path, hand-fitted the first time where a fork already has one. |
| 1.7 | 2026-12-22 | §3: `LICENSE` and `LICENSES/` are never touched by a sync. |
