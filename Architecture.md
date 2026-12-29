# ctxarx — System Design

Version 1.11 | 2026-12-29 | Production

---

## Document Purpose

Describes how a context architecture works: the session interface, the file and folder structure, the two-tier knowledge model, knowledge promotion, and dynamic routing. Read this when designing or changing how the system operates, or when setting up a new instance.

> **Routing check:** This is a design reference document. If you have not read `ROUTING.md` and completed all four Route steps, do that first. Reading this file does not authorise you to act.

---

## Index

1. [The Session Interface](#1-the-session-interface)
2. [File Structure](#2-file-structure)
3. [Two-Tier Knowledge Model](#3-two-tier-knowledge-model)
4. [Dynamic Routing](#4-dynamic-routing)
5. [Subproject Transcendence](#5-subproject-transcendence)
6. [Setting Up a New Instance](#6-setting-up-a-new-instance)
7. [Maintenance Posture](#7-maintenance-posture)
8. [Version History](#version-history)

---

## 1. The Session Interface

Each project has a single `session-log.md` file that accumulates entries chronologically. This file is the project's authoritative record — what was done, decided, questioned, and approved.

There is no dedicated application. The interface is the file. Any text editor serves equally.

### Entry format

```
## [Role or Name] — Turn N | YYYY-MM-DD

[Content — analysis, decisions, output, questions]

STATUS: [signal]
```

Human turns follow the same structure:

```
## [HUMAN] — Turn N | YYYY-MM-DD

[Approval, clarification, input, or routing override]
```

The session log only ever grows — no entries are deleted or edited after the fact.

---

## 2. File Structure

```
[repo-name]/
  README.md                           <- Human overview — what this is and how to set it up
  LICENSE                             ← Which licence covers which files, the copyright holder, how to credit
  LICENSES/                           ← The licences' full texts: CC-BY-4.0.txt, BSD-3-Clause-Clear.txt
  TEMPLATE.md                         ← Marks the template itself; nothing personal or fork-specific goes in while it exists — deleted in every fork
  AGENTS.md                           ← Entry point for every AI tool — sends sessions to ROUTING.md and holds the standing rules
  CLAUDE.md                           ← Claude Code entry point — imports AGENTS.md
  ROUTING.md                          <- LLM routing instructions — Steps 1-4
  Architecture.md                     ← This file
  MarkdownConventions.md              ← Baseline markdown rules for all files
  .github/
    copilot-instructions.md           ← VS Code + Copilot entry point — points at AGENTS.md
  .privacy/
    denylist.csv                      ← Optional committed term list for scripts/privacy-check.ps1 — empty in the template, never synced; a list kept outside every repository is preferred (§6)

  knowledge/                          ← Knowledge layer — human-approved changes only
    flow/
      operating-principles.md         ← Core principles, signals, knowledge promotion
      turn-protocol.md                ← Turn format and STATUS signals
      routing-rules.md                ← Routing logic reference
      project-types.md                ← Project type definitions and phase templates
      convention-enforcement.md       ← Which conventions are checked, judged, or unenforced
      health-check.md                 ← Whole-repo structural audit procedure
      upstream-sync.md                ← Template updates in, findings out
      git-collaboration.md            ← Multi-writer push and rebase discipline
      privacy-setup.md                ← Setting up the git metadata privacy check, step by step
      first-run.md                    ← Guided setup of a new copy, for its owner
      external-review.md              ← Findings needing a named third party's confirmation
      repo-mixing.md                  ← Using a second repository in a session: another fork (opt-in), or a competency
      restricted-tier.md              ← Opt-in companion repo for sensitive material
    domains/
      index.md                        ← Domain registry
      authoring-guidelines.md         ← Standards for writing domain knowledge
      _template/                      ← Skeleton for a new domain — copy this, not a sibling
        description.md
        knowledge.md
      [domain-name]/
        description.md                ← Scope, constraints, when to load
        knowledge.md                  ← Domain reference material
        sources/                      ← Evidentiary source files — only if this domain has any
          manifest.md                 ← Registry of the raw files in this folder

  library/                            ← Cross-domain reference-work registry — see authoring-guidelines.md §9.2
    reference-index.md                ← Registry of every reference work ever touched, stored or not
    [cornerstone-work files]          ← Stored directly here — only for cornerstone-status reference works

  projects/                           ← One folder per project
    system/                           ← Pre-created — tracks all structural changes to this system
      session-log.md                  ← Audit log of architecture decisions and changes
      TODO.md                         ← Open system work items and setup checklist
    _template/
      session-log.md
      TODO.md
    [project-name]/
      session-log.md                  ← Turn-by-turn project record
      TODO.md                         ← Open items and done list
      context/                        ← Project-specific working notes
      outputs/                        ← Phase deliverables

  scripts/
    commit-push.ps1
    validate.ps1

  incoming/                           ← Git-ignored local drop zone for handing files to a session — see below
  temp/                               ← .gitignored transient artifacts — not the same thing, see below
```

### `incoming/` vs `temp/`

Both are landing zones, but for different purposes — don't conflate them:

- **`incoming/`** — a local drop zone, git-ignored apart from its `.gitkeep`. Drop a real file here (a config export, a log, a screenshot, a document — anything easier to hand over as a file than paste inline) for a session to read and act on. Not a permanent home: a session that picks up a file here either deletes it once its purpose is served, or moves it to where it actually belongs (a project's `context/` or `outputs/`, a domain's `sources/` — wherever the content's real home is per this document). `scripts/validate.ps1` warns about every file still here, in subfolders too.

  **Why it is ignored.** Triage decides whether a file deserves a home, and often that only the information in it should be kept, not the file. A tracked `incoming/` defeats that: the next commit — `scripts/commit-push.ps1` stages everything — pushes whatever sits here, and a file deleted after triage stays in history, where removing it needs a history rewrite and a force-push. The two mistakes are not equal: a file wrongly ignored is missed by a session at once and fixed in seconds; a file wrongly committed is permanent, and often carries other people's data. So the safe behaviour is the default and the risky one is deliberate.

  **When a file must reach a session on another machine** — a cloud session sees only what has been pushed — attach it in that session directly, or force-add it on purpose: `git add -f incoming/<file>`. That commits it like any other file, history included, so do it only for a file you already know is fine to keep in this repo.

  **The ignore rule changes nothing already committed.** A file that was tracked in `incoming/` before the rule existed stays tracked, and every earlier version of it stays in history. A fork adopting the rule from an upstream sync triages what sits in its `incoming/` first, then untracks any file still waiting for triage with `git rm --cached`, which keeps it on disk. Removing a file from history is a separate decision: it needs a history rewrite and the force-push authorisation the `ROUTING.md` Hard Constraints require.
- **`temp/`** — gitignored, ephemeral. For momentary handoff between tools or within a single session only; nothing here survives a fresh clone or persists across sessions. The `ROUTING.md` Hard Constraint against starting substantive work in `temp/` is about `temp/` specifically — it does not apply to `incoming/`, whose files a session reads and triages, and which persist on the machine where they were dropped until triage moves or deletes them.

A fork that has also adopted the optional restricted-tier pattern (`knowledge/flow/restricted-tier.md`) gets a second `incoming/`, inside its companion repo, gated by that pattern's Hard Constraint. That one is specifically for material that might carry third-party sensitivity and hasn't been triaged yet. This repo's own `incoming/` carries no such gate. Its ignore rule keeps untriaged files out of history only until someone force-adds one, so material that may carry third-party sensitivity at volume still belongs in the companion repo's.

---

## 3. Two-Tier Knowledge Model

### Knowledge layer — stable

Contains what the system knows regardless of which project is active. Changes to this layer require human approval before being committed.

- **`knowledge/flow/operating-principles.md`** — shared across all sessions: core principles, signal vocabulary, knowledge promotion procedure, and layer boundary rules.
- **`knowledge/flow/turn-protocol.md`** — turn format, STATUS signal vocabulary, BLOCKED format.
- **`knowledge/domains/[name]/description.md`** — domain scope, constraints, and load conditions.
- **`knowledge/domains/[name]/knowledge.md`** — domain reference material. Each has a numbered Index — entries name key concepts so a routing LLM can decide which sections to load without reading the whole file.
- **`knowledge/domains/[name]/sources/`** — evidentiary source files a domain's knowledge cites back to, plus a `manifest.md` registry. Present only for domains that have them. See `knowledge/domains/authoring-guidelines.md` §9.1.
- **`library/`** — cross-domain reference-work registry (`reference-index.md`) and, for cornerstone-status works only, the physical files themselves, stored directly in `library/`. See `knowledge/domains/authoring-guidelines.md` §9.2–9.3.

### Project layer — append freely

Contains project-specific state that accumulates during work. The LLM appends to these files as it works, without approval gates.

- **`session-log.md`** — the living project record: everything done, decided, and approved.
- **`context/[name].md`** — current working knowledge for this project: relevant background, phase outputs, open questions, and any corrections to knowledge-layer content discovered during the project.

### Knowledge promotion

When something discovered during a project should update the knowledge layer — a factual correction, a newly identified pattern, an outdated reference — the process is:

1. Document the discovery in the project's `context/` notes.
2. Raise a `[FLAG FOR KNOWLEDGE UPDATE]` (format in `knowledge/flow/operating-principles.md` §5).
3. The flag is reviewed by the human, who approves, edits, or rejects it.
4. Only after approval is the change committed to `knowledge/`.

This gate exists because the knowledge layer is loaded by every future session. An incorrect or premature update propagates everywhere. The same gate applies, with one addition, to promoting a reference work from registry-only to physically stored in `library/` — the cornerstone rule (`knowledge/domains/authoring-guidelines.md` §9.3) requires explicit human confirmation before the file is stored.

---

## 4. Dynamic Routing

Routing is the mechanism by which the system decides what to load and what to do next. It is defined in `ROUTING.md` (Steps 1–4) and elaborated in `knowledge/flow/routing-rules.md`.

### Routing inputs

- The request content (Step 2 table match)
- The current project's last STATUS signal
- Open flags and outstanding human asks
- Explicit human override instructions
- Retirement status of matched domains/projects — `Retired` entries are excluded from default routing (`ROUTING.md` Step 4, `knowledge/domains/index.md`)

### Priority order

1. Human override
2. Hard blocker (`STATUS: BLOCKED`)
3. Approval gate
4. Explicit rework signal
5. Signal-driven default phase progression
6. Safe fallback (`STATUS: WAITING FOR HUMAN`)

---

## 5. Subproject Transcendence

A session focused on Project A may produce findings that belong in Project B (or in the knowledge layer itself). This creates a recurring tension: act immediately (convenient but untracked) or defer entirely (clean but easy to forget).

**Correct handling:**

| Finding type | Where it belongs | How to handle |
|---|---|---|
| Knowledge correction or new domain fact | Knowledge layer (`knowledge/domains/`) | Raise `[FLAG FOR KNOWLEDGE UPDATE]` — do not edit directly |
| Structural or routing improvement to the system itself | System project `session-log.md` | Raise `[FLAG FOR SYSTEM]` and append a handoff turn at session end |
| Project-specific discovery | Source project's `context/` | Document in-session in the appropriate context file |
| Template-level finding — a bug or gap inherited from the upstream template, not specific to this fork | Fork's own `projects/system/upstream-feedback.md` | Raise `[FLAG FOR UPSTREAM]` — never write directly to the upstream repo, even if it's accessible; the human relays confirmed entries. See `knowledge/flow/upstream-sync.md` §7. |

Do not act on knowledge-layer or system-layer changes from within another project's session. Surface them as flags, hand off via session-log, and resolve in the correct project.

---

## 6. Setting Up a New Instance

To fork this template for a new initiative, follow the steps below. A session can walk the new owner through them instead, in plain language, doing the file work itself: they say "set up my copy" (`knowledge/flow/first-run.md`).

1. **Create the copy, name the repo** as suits the fork — the template sets no naming convention — and **delete `TEMPLATE.md`**. For personal or confidential material, create the copy with GitHub's **Use this template** button, under the owner's own account and as **Private**, rather than as a fork: a fork of the public template is public and cannot be made private, and a fork of a private repository is deleted with it, or when its owner loses access to it, inherits its access settings, and offers pull requests back to it (`knowledge/flow/first-run.md` §3). Template updates reach either kind of copy, since the sync compares file contents (`knowledge/flow/upstream-sync.md` §2). That file marks the template itself, where nothing personal or fork-specific may go (`ROUTING.md` Hard Constraints); a fork holds its owner's own material, so the rule must not follow it there. A sync never brings the file back (`knowledge/flow/upstream-sync.md` §3).
2. **Configure your LLM entry point** — `AGENTS.md` is the entry point for every AI tool: replace `[Project Name]` there with your initiative name. Codex, Cursor, GitHub Copilot and most other tools read it by themselves. Claude Code loads `CLAUDE.md`, which imports `AGENTS.md`, and VS Code with Copilot loads `.github/copilot-instructions.md`, which points to it; neither needs a change. Keep the instructions in `AGENTS.md` alone, so every tool starts from the same rules. For a setup that reads none of these (Claude Projects, a custom system prompt), load `ROUTING.md` directly at session start.
3. **Update `ROUTING.md`** — replace the document purpose, update routing table rows.
4. **Define your knowledge domains** — copy `knowledge/domains/_template/`, rename, fill in `description.md` and `knowledge.md`. Copy the template rather than a sibling domain you already created, however similar it looks.
5. **Register domains** in `knowledge/domains/index.md`.
6. **Create your first project** — copy `projects/_template/`, rename, write Turn 1 in `session-log.md`.
7. **Remove example content** — delete `example-domain/` and `example-project/` once replaced.
8. **Initialize git** — run `git init`, add remote, push.
9. **Set up Upstream Template Sync tracking** — add the System Maintenance Pass section to your own `projects/system/TODO.md`, recording this fork's starting commit as the initial "last synced" point. See `knowledge/flow/upstream-sync.md` §2 for the exact format and the rest of this mechanism.
10. **Activate the git hooks** — run `git config core.hooksPath .githooks` once per clone. This is local git config, not something a fresh clone inherits, so it needs re-running after every fresh clone. A Claude Code session's `.claude/hooks/session-start.sh` does this automatically, except in a cloud session that starts above several repositories, which runs none of their session-start hooks; `scripts/cloud-environment-setup.sh` covers that case ("Setting up a new machine" below). Other setups need the manual command, or the machine-wide setting described there. One command activates all three hooks: the pre-commit hook enforces that system-layer edits are logged in `projects/system/session-log.md` in the same commit (`scripts/pre-commit-check.ps1`), and in the template repository refuses added lines that hold a listed term (`scripts/template-content-check.ps1`, which the pre-push hook and the Action also run); the commit-msg hook refuses a commit whose message names an AI tool or whose author or committer is not a GitHub username with its noreply address (`scripts/commit-metadata-check.ps1`), and one whose message holds personal or sensitive information (`scripts/privacy-check.ps1`); the pre-push hook enforces the Hard Constraint that pushes default to `main` unless deliberately bypassed, and re-runs both message checks on every commit not yet on a remote and on every branch and tag name (`scripts/pre-push-check.ps1`). On GitHub, `.github/workflows/privacy-check.yml` runs the same checks again on every push and pull request, after the fact. It reads your term list from the repository secret `PRIVACY_TERMS`, and once there are terms it needs the secret `PRIVACY_HMAC_KEY`, the same key as on your machines, and fails without it. Unless the repository is private, it reports a caught term without its label. The template ships an empty `.privacy/denylist.csv` and never syncs a list to forks; see "Setting up a new machine" below for where a list belongs. All three need PowerShell available — either `pwsh` or, on Windows, the built-in `powershell.exe`. Activate them only once that is true: activating hooks that cannot run leaves every commit failing for a reason nothing explains. A clone that must be used without PowerShell can have them warn instead (Script portability, below). Every environment that commits also needs a permitted identity, and each person sets their own — never commit one to the repo. Locally, set `git config --global user.name` and `user.email` to your GitHub username and noreply address. A cloud session's container commits as the tool by default, so give that environment `GIT_AUTHOR_NAME`, `GIT_AUTHOR_EMAIL`, `GIT_COMMITTER_NAME` and `GIT_COMMITTER_EMAIL` in its own settings; until then its commits are refused and the session asks.
11. **Confirm the branch-landing authorization** — `.branch-authorization` at the repo root holds a short, dated statement of the repository owner's standing consent: every session in this repo may check out `main`, merge or fast-forward its work, and push to `main` without asking, and this does not extend to force-pushing, other branches, or `--no-verify`. The template ships one, so sessions working on the template itself do not have to ask. **A new fork inherits that file, and inherited consent is not yet yours: confirm it when you create the fork.** Keep it, with your own date and, if you like, your own wording, or delete it, and sessions will ask before landing work on `main`. `scripts/sync-check.ps1` prints it at session start, which is the point — it reaches a session's context before `ROUTING.md` is read and before any conflicting instruction from a calling harness. Delete it and record nothing, and sessions launched onto an assigned branch will keep asking permission to land work on `main` every time, because the repo then states a convention and no consent. The file is consent, not a tool setting: the template's `.claude/settings.json` deliberately does not pre-approve pushes, since every fork receives that file at sync. To also skip Claude Code's own prompt before a direct `git push origin main`, add `Bash(git push origin main)` to the `permissions.allow` list in `.claude/settings.local.json`, which applies on that machine only and is kept out of git by `.gitignore`.
12. **(Optional) Set up the restricted-tier companion repo** — only if this fork will systematically handle real third-party sensitive/restricted material (personal records, confidential documents, regulated data) at volume, and only before ingesting the first real source file. See `knowledge/flow/restricted-tier.md`. Most forks won't need this — occasional sensitive content is already covered by `ROUTING.md`'s pause-and-ask Hard Constraint and the pre-commit secret-pattern check.

### Setting up a new machine

The steps above are per repository, and step 10 is per clone. These are per machine: do them once on any computer or virtual machine that will commit to this repository or a fork of it.

1. **Install git and PowerShell** — `pwsh`, or on Windows the built-in Windows PowerShell 5.1 (Script portability, below).
2. **Set the commit identity globally** to your GitHub username and its noreply address, which GitHub shows under its email settings: `git config --global user.name "<username>"` and `git config --global user.email "<ID>+<username>@users.noreply.github.com"`.
3. **Stop git from guessing an identity:** `git config --global user.useConfigOnly true`. Without it, a machine with no identity set commits as whatever git derives from the login and host names, which can be a real name. With it, git refuses to commit until step 2 is done.
4. **Clone, then activate the hooks in each clone** (step 10). Or turn them on once for the whole machine: `git config --global core.hooksPath .githooks`. Every clone on the machine, including later ones, then uses its own `.githooks` folder. The catch is that this replaces `.git/hooks` in every repository on the machine, and a repository without a `.githooks` folder then runs no hooks at all, so it suits a machine whose repositories all carry `.githooks`.
5. **Give the machine the privacy key**, if you keep a term list (step 6). `scripts/privacy-check.ps1` needs it to read the owner's hashed term list; without it, commits are still checked for shapes such as phone numbers, and a warning says the list was not. Take the key from wherever its owner keeps it, normally a password manager, and enter it at a hidden prompt, so it never appears on screen or in shell history. In PowerShell: `$s = Read-Host 'Key' -AsSecureString; git config --global privacy.hmacKey ([Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))); Remove-Variable s`. In bash: `read -rs k && git config --global privacy.hmacKey "$k"; unset k`. Never put the key in a file inside a repository.
6. **Point git at your term list**, if you keep one (`knowledge/flow/privacy-setup.md` has the whole setup, step by step). The list holds only hashes and labels, but the labels describe what is on it, so keep it outside every repository, for example in your user folder, and tell git where it is: `git config --global privacy.listPath "<path>"`. Every repository on the machine is then checked against it, and nothing about your terms is committed anywhere. Build it with `scripts/privacy-enrol.ps1`; with `-FromClipboard` it takes a whole list copied from a password manager. A list committed as `.privacy/denylist.csv` also works, but its labels and size are readable by anyone who can read the repository.
7. **Check the key's fingerprint.** `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-check.ps1 -Fingerprint` (or `pwsh -NoProfile -File …`) prints `fingerprint-v1`, eight hex characters that reveal nothing about the key. Compare them with the fingerprint kept next to the key; a mismatch means a different key, and the term list will silently match nothing.
8. **Check the identity before the first commit.** `git var GIT_AUTHOR_IDENT` and `git var GIT_COMMITTER_IDENT` should both show the username and noreply address. `scripts/sync-check.ps1` prints a notice at session start if they would be refused.

A cloud environment is a machine too. It needs PowerShell and active hooks in every repository it clones, and `scripts/cloud-environment-setup.sh` provides both: paste it into the environment's settings under Setup script, and every new session runs it. It takes the four environment variables in step 10 rather than global git config, the key as the environment variable `PRIVACY_HMAC_KEY`, and the term list as `PRIVACY_TERMS`, its rows joined by `;` if the setting takes only one line: `(Get-Content "<path>" | Select-Object -Skip 1) -join ';'`. GitHub Actions reads both from repository secrets of the same names. `scripts/privacy-repo-setup.ps1` sets them, and the branch setting, for one repository or all of them (`knowledge/flow/privacy-setup.md` §4): run it after creating a repository and whenever the list changes. A secret holds at most 48 KB, and the enrolment script warns when a list grows past that. Once per GitHub account, not per machine: turn on "Keep my email addresses private" and "Block command line pushes that expose my email" in GitHub's email settings, so a commit that slips through with a personal email is refused at the push.

### Script portability

The scripts and hooks are expected to run from more than one environment — typically a Linux container with PowerShell 7 alongside Windows machines that may have only the built-in Windows PowerShell 5.1. Three rules keep that true. Break all three at once and the validator, the session-start sync notice, the commit guard and the branch guard are all silently inert, while the session looks normal from the inside.

- **PowerShell and shell scripts, and the hooks, contain no non-ASCII characters.** Windows PowerShell 5.1 decodes a BOM-less `.ps1` using the ANSI codepage, which turns an em dash into something its tokenizer treats as a string delimiter — the file then fails to parse entirely. `scripts/validate.ps1` enforces this as an error. Where a script genuinely needs a non-ASCII character in a pattern, write it as an escape rather than a literal. A UTF-8 BOM fixes the parse too and was rejected deliberately: PowerShell 7 writes `-Encoding utf8` without a BOM, so one session on Linux strips it invisibly and the breakage returns on Windows only. Markdown is unaffected and keeps its typography — it is never parsed by PowerShell. So are other kinds of script a fork keeps under `scripts/`, such as Python, which may genuinely need non-ASCII letters in their patterns: the check scans only `.ps1`, `.psm1`, `.psd1` and `.sh` files and files without an extension, as the hooks are, under `scripts/`, `.githooks/` and `.claude/hooks/`. PowerShell files elsewhere in the repository, such as a script a project writes for one of its own Windows machines, fail the same way on that machine, so the check warns about them too: a warning rather than an error, because a broken project script breaks only itself, while a broken validator disables every other check.
- **Scripts locate `git` rather than assuming it is on `PATH`** — `PATH` first, then GitHub Desktop's bundled copy, then a standard Git for Windows install — and say so loudly when none is found. A script that proceeds without git does not fail cleanly; it reports confident, wrong results.
- **The hooks resolve their interpreter** — `pwsh`, then `powershell.exe` — and fail with an explanation naming the deliberate `--no-verify` bypass, rather than exiting 127 on a machine that simply lacks PowerShell 7. Failing is the default. A clone that someone has to use without PowerShell, such as a contributor whose tool or machine has none, can opt into a warning instead: `git config githooks.missingPowerShell warn`. Each hook then names the check that did not run and lets git go on, so that person is not left choosing between never committing and skipping every hook with `--no-verify`. Setting it is the human's decision, like `--no-verify`; a session never sets it to get a commit through. What it gives up: the GitHub Action re-runs the commit-message checks after the push, and the term check in the template repository, but nothing re-runs the structural-changes check or the branch check, so on that clone those two rest on the person alone. Any value other than `warn`, or none, keeps the hooks failing, and on a machine that has PowerShell the setting changes nothing. Windows PowerShell also gets `-ExecutionPolicy Bypass` for that one process: its default policy on Windows client editions refuses every script, so without it the hooks would fail on every commit made from Git Bash, GitHub Desktop or an editor's git panel — anywhere that has not already set a bypass of its own.
- **The hooks are stored executable.** On Linux and macOS git skips a hook without the executable bit, printing only a hint, and Claude Code cannot start `.claude/hooks/session-start.sh` at all. A commit made where git records no file modes (`core.fileMode` false, as on Windows) keeps whatever the index already holds, so a new hook file is added with `git update-index --chmod=+x <file>`. `scripts/validate.ps1` checks the stored mode of the three git hooks and the session-start hook as an error.

`.gitattributes` pins `*.sh` and `.githooks/*` to LF for the same reason: line endings otherwise depend on each machine's untracked `core.autocrlf`, and a CRLF shebang makes a hook unrunnable on Linux.

Which of these is mechanically enforced, and which is honour-system, is recorded in `knowledge/flow/convention-enforcement.md` §5.

---

## 7. Maintenance Posture

**Every maintenance mechanism in this system is triggered by a human asking. None of them runs on its own, and none of them notices that it has not run.** This is a deliberate decision, and this section exists so that a fork adopting the template knows it is the deal rather than discovering it later.

Five mechanisms say so independently, in their own words:

| Mechanism | Where |
|---|---|
| Per-domain Maintenance Pass | `knowledge/domains/authoring-guidelines.md` §8 |
| Whole-repo health check | `knowledge/flow/health-check.md` §1 |
| Upstream template sync | `knowledge/flow/upstream-sync.md` §6 |
| Version History archival | `MarkdownConventions.md` §2 |
| Quick Task Guide framing of the above | `ROUTING.md` |

Each is individually defensible. Forcing this work into every session would be worse than not doing it, and most of it is genuinely not urgent. But the five together have a cost that none of them states alone, and it is worth stating once:

- **Nothing is ever due**, nothing surfaces how long it has been, and no mechanism reports its own age.
- **The trigger conditions are circular.** "Run it when things have visibly diverged" requires someone to have already noticed the thing the pass exists to notice.
- **In practice they do not run.** Structural findings accumulate in plain sight until a human asks for an audit; no self-check surfaces them, and many turn out to be properties of the template rather than of the fork.

**So the practical reading is: this system's quality depends on a human periodically deciding to look.** If that does not fit how a given fork is used, the honest response is to add scheduling outside the repo — a calendar reminder, a CI job, a recurring task wherever that fork's work is actually tracked — rather than to assume the mechanisms above will fire.

An alternative, per-domain staleness dates with a session-start nudge, remains available if this disclosure alone proves insufficient.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | §2: `incoming/` is a git-ignored local drop zone, with why, how to force-add a file deliberately, and what the ignore rule leaves in history. |
| 1.2 | 2026-10-27 | §6 Script portability: the hooks are stored executable, and the validator checks it. |
| 1.3 | 2026-10-27 | §6 step 1: a fork's name is its owner's choice; the template no longer prescribes one. |
| 1.4 | 2026-10-28 | §6 Script portability: the ASCII rule covers PowerShell and shell scripts and the hooks, not other kinds of script a fork keeps in `scripts/`. |
| 1.5 | 2026-10-28 | §6 Script portability: the ASCII check also covers the session-start hook in `.claude/hooks/`. |
| 1.6 | 2026-12-14 | §6: a clone used without PowerShell can opt into hook warnings (`githooks.missingPowerShell`), with what that gives up. |
| 1.7 | 2026-12-14 | §6 Script portability: PowerShell files outside the three script folders are checked too, as a warning. |
| 1.8 | 2026-12-14 | §2, §6 step 2: `AGENTS.md` is every tool's entry point; `CLAUDE.md` imports it and Copilot's file points to it. |
| 1.9 | 2026-12-21 | §2, §6: the guided first run (`knowledge/flow/first-run.md`); step 1 recommends a standalone private copy over a fork for personal material. |
| 1.10 | 2026-12-22 | §2: `LICENSE` and `LICENSES/`; §6 step 1: a fork of the public template is public. |
| 1.11 | 2026-12-29 | §2: `repo-mixing.md` also covers competencies. System session-log Turn 97. |
