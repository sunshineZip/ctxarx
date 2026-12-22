# First Run

Version 1.1 | 2026-12-22 | Production

---

## Document Purpose

How a session walks the owner of a new copy of this template through its setup, in plain language, doing the file work itself. `Architecture.md` §6 remains the reference list of setup steps; this file is the conversation that carries them out, written for an owner who is not a developer and may plan to keep personal material in the copy.

> **Routing check:** Load this file when the human says this repository is their own new copy of the template ("set up my copy"), or when `TEMPLATE.md` exists and the human says the repository is not the template they maintain. Never in the template itself.

> **Edit guard:** Changes to this file are system-layer work. Route to `projects/system/` and record the change in `session-log.md` before editing.

---

## Index

1. [When This Applies](#1-when-this-applies)
2. [How to Run the Walkthrough](#2-how-to-run-the-walkthrough)
3. [Before Anything Personal: Where the Copy Lives](#3-before-anything-personal-where-the-copy-lives)
4. [The Steps](#4-the-steps)
5. [Keeping Personal Material Safe](#5-keeping-personal-material-safe)
6. [Finishing](#6-finishing)
7. [Version History](#version-history)

---

## 1. When This Applies

A new copy starts with every file the template has, `TEMPLATE.md` included. Until that file is deleted, every session in the copy is told at start-up that it is in the template, where nothing personal may go, and will refuse the owner's material. So the first session in a new copy runs this walkthrough before any other work.

**Confirm before acting.** Ask: "Is this repository your own new copy, made from the template, rather than the template itself?" Only a yes from the human starts the walkthrough. Supporting signals, never a substitute for the answer: where the GitHub CLI works, `gh api repos/<owner>/<repo> --jq '{private, fork, parent: .parent.full_name, template: .template_repository.full_name}'` shows whether the repository is private, a fork, or made from a template. A session that cannot tell, or is told this is the template, stops here.

---

## 2. How to Run the Walkthrough

- **Speak plainly.** The owner does not need file names, git terms or this file's section numbers. Say what each step is for and what will change, in a sentence or two.
- **One step at a time.** Explain the step, do it once the owner agrees, say what was done. A step the owner wants to skip is recorded as skipped in the closing turn (§6), not silently dropped.
- **The owner decides; the session does the work.** File edits, commits and checks are the session's. Anything on the owner's GitHub account, password manager or machine settings is the owner's, with the session saying exactly where to click or what to type.
- **Nothing personal before §3 and §4 step 1 are done.** Until `TEMPLATE.md` is gone, the template's rule still holds, and until the copy is confirmed private and the commit identity is right, a personal detail committed now stays in the history.
- **Secrets never pass through the session.** Keys, passwords and term lists stay in the owner's hands (`knowledge/flow/privacy-setup.md` §2).

---

## 3. Before Anything Personal: Where the Copy Lives

Check these first. If any fails, fix it before step 1 in §4; moving material later does not remove it from where it has been.

1. **The repository is private.** On GitHub a private repository shows "Private" next to its name. A fork has its upstream's visibility, and GitHub does not let a fork's visibility be changed: **a fork of the public template is public.** Any other copy is private only if it was created that way.
2. **The copy is the owner's own, not a fork, when it will hold personal or confidential material.** A fork of the public template is public, so it is never used for such material. A fork of a private repository, such as someone's own private copy shared with a friend, is private but stays tied to it:
   - If the template's owner removes the fork owner's access, or deletes the template, GitHub deletes the fork with everything in it.
   - Private forks inherit the template's access settings, so people with access to the template may be able to see into the fork.
   - The fork's "Contribute" button opens a pull request to the template, which would show the fork's commits to the template's owner.

   The right copy is made with GitHub's **Use this template** button, choosing the owner's own account and **Private**: a separate repository with no link back and a single starting commit. If the copy is a fork, say so, explain why (public, or tied to its upstream), and recommend recreating it that way before anything personal goes in. Template updates still reach a copy that is not a fork (`knowledge/flow/upstream-sync.md` §2).
3. **The owner's GitHub email settings** have "Keep my email addresses private" and "Block command line pushes that expose my email" turned on (GitHub settings, Emails). Without them a commit can carry a personal email address into the history.

---

## 4. The Steps

Each step names the `Architecture.md` §6 step it carries out.

1. **Make this the owner's copy, not the template** (§6 step 1). Delete `TEMPLATE.md` and commit that alone, with a neutral message. From this commit on, the template's no-personal-content rule no longer applies here.
2. **Commit identity** (§6 step 10, "Setting up a new machine"). Commits must come from the owner's GitHub username and its noreply address, never a real name or personal email. Check with `git var GIT_AUTHOR_IDENT`; if wrong, show the owner how to set it for their machine or cloud environment. Never guess one.
3. **Name the copy** (§6 step 2). Ask what this copy is for, in a line, and put that in `AGENTS.md` in place of `[Project Name]`. Keep it general if the owner prefers; the line is read by every session.
4. **Consent to push** (§6 step 11). `.branch-authorization` holds the template owner's consent, not this owner's. Explain in a sentence what it allows: sessions save finished work to the main line without asking each time, and never force-push. Then, as the owner chooses, rewrite it with today's date as their own consent, or delete it so sessions ask every time.
5. **Start the system record fresh** (no §6 step; the copy inherits the template's own). `projects/system/session-log.md` holds the template's history and `projects/system/TODO.md` the template's own work list; neither is this owner's work.
   - Session log: append a turn saying the copy was created, that every turn above it is the template's history inherited at creation, and that this copy's own record starts here. Never delete or edit the turns above (`ROUTING.md` Hard Constraints, append-only).
   - TODO: replace the template's open items, backlog and done list with this copy's own, keeping the header, the Fresh-fork setup checklist and the System Maintenance Pass from step 6. The template's items reach the copy through template updates when they are done.
   - `projects/system/context/` holds the template's planning notes; leave it, or delete it if the owner prefers.
6. **Track template updates** (§6 step 9). Ask for the template's address; in a copy made with Use this template, `gh api repos/<owner>/<repo> --jq .template_repository.html_url` shows it. Add the System Maintenance Pass to `projects/system/TODO.md` and write `projects/system/upstream-baseline.txt` from the commit the copy was created at, before any setup change: in a copy made with Use this template, its only starting commit (`git rev-list --max-parents=0 HEAD`). The format and the tracked paths are in `knowledge/flow/upstream-sync.md` §2–3. Template updates need read access to the template; without it they wait, and nothing in the copy is affected.
7. **Checks on every commit** (§6 step 10). In Claude Code the session-start hook turns them on. Elsewhere, check that PowerShell is installed and run `git config core.hooksPath .githooks`. For a cloud environment, point the owner to `scripts/cloud-environment-setup.sh` and the environment's own settings for the identity variables.
8. **First project, now or later** (§6 steps 3–7). Ask whether to set up the first subject area and project now. If yes, follow `ROUTING.md`'s Quick Task Guide ("This is a fresh fork…"). If later, leave the example domain and project in place; they are removed once real ones exist.

---

## 5. Keeping Personal Material Safe

Tell the owner these before the first personal file, in plain words, and let them choose:

- **What a private repository means.** Only the owner and anyone they invite can see it, along with GitHub under its own terms and any app given access to it. Whatever AI tool the sessions run in reads the files it works on, under that provider's terms. Anyone invited later sees the whole history, not just the current files.
- **Git keeps everything.** Deleting a file or a line does not remove it from the history. Removing it there means rewriting history, which is slow and easy to get wrong. The safe habit is to think before committing, not to rely on deleting later.
- **What the sessions already do.** Every session pauses before writing a secret or another person's confidential details into a file, and asks (`ROUTING.md` Hard Constraints). Passwords and keys never go into the repository at all. Commit messages are checked for shapes such as email addresses, phone numbers and ID numbers.
- **What the template's licence means for the copy.** The template's own files are under the licences in `LICENSE`; what the owner adds is theirs. A copy kept private owes nothing. If they ever share the copy, they keep `LICENSE` with it and credit the template as its README shows.
- **Files to hand to a session without saving them:** drop them in the `incoming/` folder. Nothing there is committed unless deliberately added (`Architecture.md` §2).
- **Optional, stronger:**
  - A personal term list, so commit messages are also checked for the owner's own names, addresses and numbers: `knowledge/flow/privacy-setup.md`. Worth doing; it can wait until the copy is in use.
  - A separate companion repository for large amounts of other people's sensitive material, such as records or correspondence: `knowledge/flow/restricted-tier.md`. Set up before the first such file, or not at all.

---

## 6. Finishing

1. Run `scripts/validate.ps1` and fix what it reports.
2. Append a closing turn to `projects/system/session-log.md`: the steps done, any skipped and why, and what is left on the Fresh-fork setup checklist.
3. Commit and push, then tell the owner in a few plain sentences what is now set up and what to say to start real work.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-12-21 | Initial version: a guided first run for a new copy, written for an owner who is not a developer. |
| 1.1 | 2026-12-22 | §3: a fork of the public template is public, so personal material never goes in one; §5: what the template's licence means for a copy. |
