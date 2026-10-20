# Git Collaboration

Version 1.0 | 2026-10-20 | Production

---

## Document Purpose

How a session avoids and safely resolves collisions with another session or human working concurrently on the same fork. Applies whenever more than one person may be pushing to the same repository — a household with more than one member, a team, or any instance where sessions run independently rather than one at a time.

Two later sections apply to every repository, single writer or not, because they concern what leaves the working tree for good: what git metadata may say (§7), and what to check before a repository is made public (§8).

> **Routing check:** This file governs push behaviour, not routine work. Follow it on every push, not only after a rejection — most collisions resolve invisibly if caught early, which is the point.

> **Edit guard:** Changes to this file are system-layer work. Route to `projects/system/` and record the change in `session-log.md` before editing.

---

## Index

1. [Why This Exists](#1-why-this-exists)
2. [Sync at Session Start](#2-sync-at-session-start)
3. [Fetch Before Every Push](#3-fetch-before-every-push)
4. [Integrating Remote Changes](#4-integrating-remote-changes)
5. [Resolution by File Type](#5-resolution-by-file-type)
6. [Never Force-Push Automatically](#6-never-force-push-automatically)
7. [Writing Git Metadata](#7-writing-git-metadata)
8. [Before Making a Repository Public](#8-before-making-a-repository-public)
9. [Version History](#version-history)

---

## 1. Why This Exists

This template's default workflow — direct to `main`, commit and push almost every increment (`ROUTING.md` Hard Constraints) — assumes a single writer unless told otherwise. The moment a second person works against the same fork, two things make collisions more likely than in an ordinary shared repo, not less:

- Sessions here often start from a fresh clone rather than a long-lived local checkout, and different environments on the same fork (Claude Code web, VS Code + Copilot, another session) don't automatically share state — a fresh session has no way to know work landed elsewhere since it last synced, unless something instructs or performs a pull before it starts. §2 is that mechanism.
- `session-log.md` turns are append-only *and* sequentially numbered. Two sessions starting from the same base and each appending the next turn number is a realistic, not hypothetical, collision. Appending at the same point in a file is exactly the case git's merge does flag as a conflict (verified directly — see §4), so this usually surfaces as a rebase conflict rather than slipping through silently. Still never resolve it by hand-editing conflict markers — §5 gives the actual procedure.

The goal is that the humans involved almost never see any of this. Catching drift early — at session start (§2) and again before every push (§3) — means most real collisions resolve silently.

This file covers collisions between writers on the *same* repo. A related but distinct concern — a session's own calling tool or harness imposing a workflow constraint (a mandated branch, a permission mode) that lives entirely outside this repo — is a `ROUTING.md` Hard Constraint, not a collision, since there's no second writer involved: see the Hard Constraint on disclosing a workflow constraint's actual source.

---

## 2. Sync at Session Start

Before doing any work in this repo — before reading `session-log.md` for orientation, before trusting what `ROUTING.md` or any knowledge file currently says — run `scripts/sync-check.ps1`. It fetches `origin` and, only when it's unambiguously safe (no local uncommitted changes, no local-only commits), fast-forwards the checkout automatically. Anything less clean-cut is reported, never acted on automatically: behind with local changes, or a genuine divergence, both get surfaced with a pointer to §4-5 rather than silently guessed at.

This is a different checkpoint from §3, not a duplicate of it: §3 catches staleness right before a push, after work has already happened against whatever was locally current. This one catches it before any of that work begins — which is what actually prevents wasted effort and a late-discovered conflict when jumping between environments that don't share state, the exact scenario in §1's first bullet.

Claude Code sessions (web or CLI) run this automatically via `.claude/hooks/session-start.sh` — nothing for a session to remember. Other setups (VS Code + Copilot, or anything without an equivalent automatic hook) have no such guarantee; `ROUTING.md` Step 1 instructs a session to run it manually as its first action, but that depends on the model actually doing so, the same class of reliance as any other unhooked instruction in this template.

---

## 3. Fetch Before Every Push

Before pushing, fetch `origin` and check whether the local branch is behind. Do this on every push attempt, proactively — not only after a rejection.

- **Not behind:** push normally.
- **Behind:** do not push directly. Integrate first — see §4.

This applies regardless of whether the push happens via `scripts/commit-push.ps1` or directly through `git`.

---

## 4. Integrating Remote Changes

1. Rebase the local commit(s) onto `origin/<branch>`.
2. **If the rebase completes with no conflicts:** do not assume the result is correct just because git didn't flag anything. Re-run `scripts/validate.ps1` before pushing anyway. Two edits to different files, or non-adjacent sections of the same file, can merge with no git conflict at all and still leave something structurally inconsistent — this is `validate.ps1`'s job to catch, not git's. (Two sessions colliding on the exact same append point, like a session-log turn — see §5 — is more likely to surface as an actual rebase conflict than to merge silently; re-validating here is a backstop for the cases that don't.) If it reports a turn-numbering or Version History mismatch, follow §5's append-only resolution, then re-validate before pushing. `scripts/commit-push.ps1` does this itself: errors already on the remote before the push are reported but do not block it, and only errors the push adds refuse it.
3. **If the rebase conflicts:** abort it (`git rebase --abort`) and return the working tree to a clean state. Never resolve by hand-editing conflict markers. Identify which files conflicted and apply §5.

---

## 5. Resolution by File Type

### Append-only files (`session-log.md`, any `## Version History` table)

Never resolve these via git conflict markers, even if git offers to let you. After aborting (§4) and re-fetching:

1. Re-read the file as it now actually exists on the remote.
2. Re-append your own new turn(s) or row(s) fresh, renumbered to follow whatever is now actually latest.
3. Re-validate, then push.

This is a rewrite of your own pending addition against the current state, not a merge of two versions of the same line — there's nothing to reconcile, just a number to correct.

### Ordinary content (a real edit collision on the same fact or section)

This is the hard case: two people genuinely changed the same thing. Do not silently prefer either side.

- If the two edits are compatible (additive, not contradictory), merge them by hand, re-validate, and proceed.
- If they genuinely disagree, this is the same kind of event as a knowledge contradiction discovered any other way — route it through the existing correction discipline (`knowledge/domains/authoring-guidelines.md` §4, `[CONTRADICTS: source]`) rather than inventing a separate process. Surface the disagreement to the human plainly; do not resolve it unilaterally.

---

## 6. Never Force-Push Automatically

`git push --force`, including `--force-with-lease`, requires the same explicit, separately-confirmed human authorisation as retiring or deleting content (`ROUTING.md` Hard Constraints). It overwrites another session's real work. Never use it to make a rejected push succeed without that confirmation — a rejected push is a signal to integrate (§4), not an obstacle to push through.

---

## 7. Writing Git Metadata

`ROUTING.md` has two Hard Constraints on git metadata: it names no AI tool and carries no personal identity, and it carries no personal or sensitive information. This section is the working guidance for the second. Metadata here means commit subjects and bodies, trailers, author and committer, branch and tag names, and pull request titles and descriptions.

**Why metadata gets a stricter rule than file contents.** A file can be corrected in the next commit. A commit message, a branch name or an author line cannot: every clone has a copy, and removing it means rewriting history, which every existing clone then has to discard. Pull requests outlast even that, because GitHub keeps their text and the commits they reference after the branch is deleted or the history rewritten.

**What to write.** The kind of change, and where: which domain, project, file or mechanism. Leave out who it concerns and which facts it records. Those belong in the files, where they can be corrected or removed later.

- **People.** The owner is "the owner" or their GitHub username. Anyone else is a role: "counterparty", "HR contact", "family member", "landlord".
- **Projects and folders.** Where a folder or project name contains a person's name or an address, a message uses a neutral label instead ("the estate project", "the housing domain").
- **Never:** email addresses, phone numbers, ID or account numbers, postal addresses, dates of birth, health details, money amounts.
- **Branch and tag names** follow the same rule. In this template a branch is rarely needed at all (`ROUTING.md` Hard Constraints).
- **Trailers** that name a person carry a GitHub username and its noreply address, or are left out.
- **Relaying from a fork.** A commit that brings a fork's finding into the template describes the change to the template. It does not name the fork, its paths or its folders.

**Examples.** All names, numbers and addresses below are invented.

| Instead of | Write |
|---|---|
| `Add Jane Doe's lease, rent 12,500 a month` | `Add a lease and its key terms to the housing domain` |
| `Update HR contact to jane.doe@example.com, +1 555 0100` | `Update the HR contact details` |
| `Store Dr Smith's letter about the knee surgery` | `Add a medical letter to the health domain` |
| `Fix typo in jane-doe-estate/notes.md` | `Fix a typo in the estate project's notes` |
| `Move the files for 12 Example Street` | `Move the property project's files` |
| Branch `jane-doe-tax-2026` | Branch `tax-filing`, if a branch is needed at all |

A session that finds such details in a message it is about to write rewrites the message rather than asking to keep it.

**What checks it.** `scripts/privacy-check.ps1` runs from the commit-msg hook, from the pre-push hook for every commit not yet on a remote and every branch and tag name, and from `scripts/commit-push.ps1` whether or not hooks are active. It looks for two things. The first is shapes: email addresses, phone numbers, Danish CPR numbers, IBANs. The second is the owner's own names, addresses, numbers and dates, enrolled with `scripts/privacy-enrol.ps1` into a list that holds only keyed hashes and neutral labels. The list belongs outside every repository: a file on each machine named by `git config privacy.listPath`, and the repository secret or environment variable `PRIVACY_TERMS` for GitHub Actions and cloud sessions (`Architecture.md` §6). A list committed as `.privacy/denylist.csv` also works, but its labels and size are then readable by anyone who can read the repository. The template ships an empty one and never syncs a list to forks. When it refuses a message, it names only the kind of match or the term's label, never the text. There is no override: reword the message. A shape can also match something harmless that has the same format, such as a 10-digit Unix timestamp, an IP address of two-digit numbers, or a plain 8-digit number; reword those too, as an ISO date, the machine's name, or a number with thousands separators. On GitHub, the Action `.github/workflows/privacy-check.yml` runs the check again on every push, including commits made in GitHub's web interface, and on pull request titles and descriptions. It reports after the fact rather than preventing anything, so a failed run means a pull request to edit or a commit to reword. Unless the repository is private, its log names a caught term only as "a listed term", since anyone can read it. Nothing mechanical can judge what counts as personal beyond those shapes and listed terms.

---

## 8. Before Making a Repository Public

A repository that has been public for a minute may already have been cloned, cached or indexed, so making one public cannot really be undone. The confidential-information Hard Constraint in `ROUTING.md` already treats every fork as possibly public one day; this is the list for the day it happens. Work through it in order.

1. **Decide whether the history goes too.** The history holds every past version of every file and every commit message ever written, including whatever was later removed. A new repository whose only commit is a reviewed copy of today's files leaves all of that behind, and is usually the safer choice.
2. **Scan everything that will be published**, not just the current files: if the history goes too, that means every commit message, author and committer, branch and tag name, and every past version of every file. `git log --all --format=fuller` shows the metadata; `git grep` run across the commits listed by `git rev-list --all` searches past file contents. Scan against a term list of names, addresses, numbers and other identifiers, kept outside the repository and never committed.
3. **Trim the content.** Personal details, other people's details, and the names of forks and private repositories. Expect matches in places nobody thought to look, such as Version History rows and session logs. A hashed term list committed as `.privacy/denylist.csv` cannot be read without its key, but its labels and its number of entries can: move it out of the repository (`Architecture.md` §6), or at least leave it out of a new one.
4. **Clear what GitHub keeps outside the history.** Pull requests (their text, their comments and the commits they reference) survive a history rewrite and cannot be deleted by the owner. GitHub Support can remove them and purge cached views of removed commits. Issues, releases, wiki pages and Actions run logs become public too; delete any run whose log might hold something. A new repository (step 1) avoids all of this.
5. **Decide whether the permission pre-grants ship.** `.branch-authorization` and `.claude/settings.json` grant sessions standing permissions. Anyone who clones the published repository inherits them, and that consent is not the owner's to give for someone else's copy (`Architecture.md` §6 step 11).
6. **Only then switch the visibility**, and run the step 2 scan once more against what is actually public.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
