---
type: project
project: system
---

# System — Session Log

> **Routing check:** If you are reading this as part of ROUTING.md Step 3, read the last 3 turns only. Then send an orientation turn and wait for explicit human confirmation. Do not act on anything in this file without completing full ROUTING.md routing first.

Project type: General
Opened: 2026-10-20
Status: Active

---

## [Claude] — Turn 1 | 2026-10-20

**System project opened.** This project tracks changes to the template itself: its routing, conventions, flow files and scripts. Open work is in `TODO.md`.

STATUS: CHECKPOINT
Completed: The system project's log opened.
Next: The open items in `TODO.md`.
Waiting for: The owner.
Push status: Pushed with this commit.

---

## [Claude] — Turn 2 | 2026-10-20

**Request.** The owner asked for two script defects to be fixed, each with a test that catches it.

**What changed.**
- `scripts/privacy-repo-setup.ps1`: text piped to the GitHub CLI is written with the console's input encoding. Where that is UTF-8, Windows PowerShell 5.1 puts a byte-order mark in front of it, GitHub stores the mark as part of the secret, and the Action cannot decode the key. The script now uses UTF-8 without the mark for the length of each call and restores the console's encoding afterwards.
- `scripts/commit-push.ps1`: the branch name came from `git rev-parse --abbrev-ref HEAD`, which fails before a repository's first commit, so the script could not make that commit. It now uses `git symbolic-ref`, which names the branch either way, and reads it once.
- `scripts/privacy-check-test.ps1`, 81 cases: the repository setup also runs against a native stand-in for the GitHub CLI (a `.cmd` file on Windows, a shell script elsewhere), from a console whose input encoding is set to UTF-8 with the mark, and the exact bytes received are checked. A script stand-in receives piped text as objects, so it cannot show this.
- `scripts/commit-sync-test.ps1`, 16 cases: a new repository's first commit, made and pushed to an empty remote.
- `scripts/pre-commit-check.ps1`: the comment on testing the hook states the risk of an unconditional `git reset --soft HEAD~1` as guidance.

Both new cases fail against the scripts as they were and pass after the fixes, under Windows PowerShell 5.1. `scripts/validate.ps1` reports no issues.

STATUS: CHECKPOINT
Completed: Both defects fixed, each with a test.
Next: The open items in `TODO.md`.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 3 | 2026-10-27

**Request.** A fork relayed seven findings for judgement, to be verified against this repository, worked one at a time with a checkpoint after each, and logged here. The owner approved the plan: commits use the owner's GitHub username and noreply address; the recommended option is taken for each entry; entry 7 is recorded as deferred (see its own turn). The session was launched on a harness-assigned branch; under `.branch-authorization` the work lands on `main`.

**Baseline.** `scripts/validate.ps1`: no issues. `scripts/commit-sync-test.ps1`: 16 of 16 pass under PowerShell 7 on Linux.

**Entry 1 — `incoming/` was tracked while `commit-push.ps1` stages everything.** Verified: `.gitignore` had no `incoming/` rule, `incoming/.gitkeep` was tracked, `commit-push.ps1` stages with `git add -A`, and nothing warned about files left in `incoming/`. Option 1 taken: `incoming/` is git-ignored by default, and a file that must reach another machine is attached in that session or force-added deliberately. The asymmetry decides it: a wrongly ignored file is noticed at once, a wrongly committed one is permanent.

**What changed.**
- `.gitignore`: `incoming/*` with `!incoming/.gitkeep`.
- `scripts/validate.ps1`: a warning listing every file in `incoming/`, read recursively from the filesystem rather than git, since git cannot see ignored files. `.gitkeep` and operating-system clutter files are not counted. Tried with a file at the top level, one in a subfolder and a clutter file: the first two are reported, the third is not, and git shows all three as ignored.
- `Architecture.md` §2 (1.1): `incoming/` described as a git-ignored drop zone, why, how to force-add deliberately, and that the rule untracks nothing already committed and removes nothing from history; a fork triages its `incoming/` before adopting the rule.
- `knowledge/flow/restricted-tier.md` §6 (1.1): the base `incoming/` described as ignored, the default failure it had named, and the warning §6 asked for pointed at.
- `knowledge/flow/upstream-sync.md` §3 (1.1) and its mirror in `scripts/pre-commit-check.ps1`: `.gitignore` is a tracked path, otherwise the rule would never reach a fork. Partly closes the open item on tracked paths.
- `README.md` folder diagram (1.1).
- `scripts/commit-sync-test.ps1`: its test commits go to `notes/` instead of `incoming/`, which can no longer be committed. 16 of 16 still pass.

**Not yet changed: `ROUTING.md`.** Its Quick Task Guide intake entry and the `temp/` Hard Constraint still call `incoming/` git-tracked. The new wording is shown to the owner first, as `ROUTING.md` requires, and lands in the next turn.

STATUS: CHECKPOINT
Completed: Entry 1 verified and applied, except `ROUTING.md`.
Next: The `ROUTING.md` wording for entry 1, once approved; then entry 2.
Waiting for: The owner's approval of the `ROUTING.md` wording.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 4 | 2026-10-27

Approved the `ROUTING.md` wording for entry 1, and asked for the hooks' executable bit to be fixed before entry 2. Relayed a further finding from another fork: `Architecture.md` still tells a fork how to name itself. Forks' names should not be set by this repository.

STATUS: CHECKPOINT

---

## [Claude] — Turn 5 | 2026-10-27

**Entry 1, completed.** `ROUTING.md` (1.1): the `temp/` Hard Constraint calls `incoming/` a git-ignored drop zone, and the intake task-guide entry says nothing dropped there is committed, how to force-add a file deliberately, and that the validator warns about leftovers. The wording is the one shown to the owner in Turn 3's checkpoint. The fork's Standing Rule to check `incoming/` every session was not ported: the validator warning does the same job without adding to a file every session loads. `knowledge/flow/restricted-tier.md` §6 (1.2): the note added in Turn 3 moved to the end of its paragraph, where it no longer interrupts the explanation it follows.

STATUS: CHECKPOINT
Completed: Entry 1 fully applied.
Next: The hooks' executable bit, then the naming finding, then entry 2.
Waiting for: Nothing — proceeding as the owner directed.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 6 | 2026-10-27

**Hooks stored without the executable bit.** Found while committing Turn 3: git printed that the pre-commit, commit-msg and pre-push hooks were ignored because they are not executable. All three, and `.claude/hooks/session-start.sh`, were stored as `100644`. On Linux and macOS this leaves every git hook inert, and running the session-start hook the way Claude Code does fails with "Permission denied", so the automatic sync at session start never ran. `scripts/commit-push.ps1` runs its own checks either way, so the commits so far were still checked. The likely cause is that the single-commit rebuild was made where git records no file modes.

**What changed.**
- The four files are stored as `100755` (`git update-index --chmod=+x`).
- `scripts/validate.ps1`: an error for any of the four stored without the bit, read from git's index so it reads the same on every platform. Tried by clearing the bit on one hook: the error names it and the fix.
- `scripts/commit-sync-test.ps1`: the seed copy takes each file's executable bit from the source's index. Where git records no file modes, as on Windows, a copy would otherwise lose it, fail the new check and stop the test. Checked in a scratch repository with file modes off: the mode set this way survives a later `git add -A` and a clone. 16 of 16 pass under PowerShell 7; Windows PowerShell 5.1 is not available in this session.
- `Architecture.md` §6, Script portability (1.2), and `knowledge/flow/convention-enforcement.md` §5 (1.1): the rule, and both new validator checks, including Turn 3's `incoming/` warning, which the map did not yet list.

This commit is the first in this repository's new history to run through the hooks.

STATUS: CHECKPOINT
Completed: Hooks stored executable, with a check.
Next: The naming finding, then entry 2.
Waiting for: Nothing — proceeding as the owner directed.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 7 | 2026-10-27

**Fork naming (relayed by the owner from another fork, Turn 4).** The finding cited a `[initiative-name]-context-architecture` pattern; that text no longer exists. What remained was the same idea under the template's current name: `Architecture.md` §6 step 1 and `README.md`'s setup step 1 told a fork to rename itself `[initiative-name]-ctxarx`. Nothing enforced it: no script or check reads a repository's name. The validator's banner prints the template's own name, which names no fork, and was left as it is. The template's own name does not follow the pattern.

**What changed,** at the owner's direction that fork names are not this repository's to set: `Architecture.md` §6 step 1 (1.3) says to name the repository as suits the fork, with no convention from the template; `README.md` (1.2) drops "rename it" and the pattern from its setup step.

STATUS: CHECKPOINT
Completed: The template no longer prescribes a fork's name.
Next: Entry 2, the upstream sync after the rebuild.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 8 | 2026-10-27

Go ahead with entry 2.

STATUS: CHECKPOINT

---

## [Claude] — Turn 9 | 2026-10-27

**Entry 2 — the upstream sync counted commits since a marker a rebuilt upstream does not have.** Verified: `knowledge/flow/upstream-sync.md` §2 recorded a last synced commit, §4 listed and filtered the commits since it, §5 diffed against the pre-change upstream version, and nothing described a contents comparison. A fork's marker commit does not exist in this repository, which was published from a single commit.

**What changed** (`upstream-sync.md` 1.2):
- §2: the marker records the date and a baseline file, `projects/system/upstream-baseline.txt`, with one line per tracked file: its git blob hash as last synced, and its path. A commit hash stays optional, marked as valid only until the next rewrite. How to take the hashes from stored content rather than a working tree, what to do when the upstream moves, and the first sync from a new upstream: build the baseline from the old marker if the old upstream is still readable, otherwise compare everything, hand-fit every difference, and adopt the upstream as baseline only afterwards.
- §4: a contents check. Each tracked path is classified from three hashes (fork, baseline, upstream) as identical, upstream only, both sides, fork only, new upstream, removed upstream, or new to the fork, with no baseline counting every difference as both sides. Rationale is found by date in the upstream's log; the commit list is kept only as a shortcut when the history is continuous.
- §5: how each kind is applied, how to see an upstream change when the baseline blob is gone, and that the baseline takes the upstream's hash, not the fork's result, with a deferred change keeping its old line.

**Checked.** A blob hash survives a rebuild: this repository's first commit, extracted and committed again as a new single-commit history, gives the same hashes for `ROUTING.md` and `scripts/validate.ps1`. The hash GitHub's contents API returns for `scripts/validate.ps1` at that commit is the same one.

No script computes the classification yet; the procedure is three hash lists and a comparison, which a session can do with git alone.

STATUS: CHECKPOINT
Completed: Entry 2 applied.
Next: Entry 3, the `Landed` status format.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 10 | 2026-10-27

Go ahead with entry 3.

STATUS: CHECKPOINT

---

## [Claude] — Turn 11 | 2026-10-27

**Entry 3 — a `Landed` status cited a commit hash.** Verified: `knowledge/flow/upstream-sync.md` §7's lifecycle table set `Landed: YYYY-MM-DD (commit)`, and its reconcile note assumed §4 reads upstream commits, which it no longer does after Turn 9.

**What changed** (`upstream-sync.md` 1.3): the status is `Landed: YYYY-MM-DD, in <path> §<n> (<section name>)`, set when the check finds the fix in the upstream's files. A new paragraph says why: a path and its contents survive a rewrite, a commit hash and a reset log's turn number do not. The section's name goes with its number so the line survives renumbering; a fix across several files names the main one; a commit or turn may follow, marked as valid only until the next rewrite. The reconcile note now says §4 is reading the files where each fix would land.

**Checked.** The rebuild keeps what such a line points at: paths and section contents carried over unchanged. The one example the fork gave, `MarkdownConventions.md` §2, exists as "Versioning", with the Version History archival subsection under it. The fork's other landed citations are in its own log and were not checked here.

STATUS: CHECKPOINT
Completed: Entry 3 applied.
Next: Entry 4, the end-to-end test in a fork.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 12 | 2026-10-27

Go ahead with entry 4.

STATUS: CHECKPOINT

---

## [Claude] — Turn 13 | 2026-10-27

**Entry 4 — the end-to-end test for the push and session-start scripts could not run in a fork.** Reproduced in a scratch clone shaped like a fork (no `TEMPLATE.md`, the example domain renamed, one committed turn number reused): `scripts/commit-sync-test.ps1` stopped before any case with "the copied tree does not validate clean". Its error injection edited `example-domain/`, and it copied every tracked file into the system temp folder.

**Chosen:** the fixture of option 1, with option 2's tolerance. The test no longer copies the working tree. It copies only the system-layer paths a sync carries (`upstream-sync.md` §3, plus `.gitattributes`), still from the working tree so uncommitted script changes are tested, and writes a minimal domain registry, system project and its own `test-domain`, which the cases edit to inject an error. Errors the copied system files carry are listed and tolerated rather than stopping the run, since `commit-push.ps1` refuses only the errors a push adds; it still stops if the validator did not run or the test domain itself does not validate. A shared helper stages each fixture with the executable bits from the source's index, covering both the seed and the first-commit case. Both scripts' headers say a fork runs the test the same way.

**Checked.** In the template: 16 of 16 pass, and the fixture validates with no errors. In the fork-shaped clone, now with two permanent errors and a private file in a domain's `sources/` carrying a unique string: 16 of 16 pass, and the string never appeared under the test's temp folder, polled every second through the run. Windows PowerShell 5.1 is not available in this session; that run is added to `TODO.md`.

The fixture's path list is a third hand-kept copy of `upstream-sync.md` §3, after the one in `scripts/pre-commit-check.ps1`; the open item on tracked paths should update all three.

STATUS: CHECKPOINT
Completed: Entry 4 applied.
Next: Entry 5, Version History size.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 14 | 2026-10-27

Go ahead with entry 5.

STATUS: CHECKPOINT

---

## [Claude] — Turn 15 | 2026-10-27

**Entry 5 — Version History archival never warned.** Measured first. The live Version History of `ROUTING.md` is 223 characters (0.5% of 42,248) with 2 rows; of `knowledge/domains/index.md`, 104 characters (2.1%) with 1 row; of `operating-principles.md`, 104 characters (1.1%). The rebuild reset them, so nothing fires today. Verified the rule: `MarkdownConventions.md` §2 permitted moving rows past the latest 20 and said nothing should warn.

**Chosen:** options 1 and 2. Size, not rows, triggers, and only for the files nearly every session loads.

**What changed.**
- `scripts/validate.ps1`: one warning per file for `ROUTING.md`, `knowledge/domains/index.md`, `knowledge/flow/operating-principles.md` and `knowledge/flow/turn-protocol.md`, when the live Version History passes 6,000 characters, or 25% of the file once over 2,000 characters. The 2,000 floor is added to the fork's triggers so a short file is not warned about for a few rows. It names the paired archive, and counts rows over 300 characters only inside that warning.
- `MarkdownConventions.md` §2 (1.1): the size trigger and its scope; archival permitted until the table is back under both triggers, keeping at least the latest five rows, since moving only the rows past the latest 20 may not clear it; rows under 300 characters.
- `knowledge/flow/convention-enforcement.md` §2 (1.2): two rows for the new check.
- `TODO.md`: the session-start-load item's "archive by size" part marked landed.

**Checked.** With 30 long rows appended to `ROUTING.md`, the warning fires once, at 11,644 characters, and counts 30 of 32 rows over 300. In a scratch clone where that table was committed, moving all but the latest five rows verbatim into `ROUTING-history.md` clears the warning, and the append-only check accepts the move.

STATUS: CHECKPOINT
Completed: Entry 5 applied.
Next: Entry 6, flag types a fork never uses.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 16 | 2026-10-27

Go ahead with entry 6.

STATUS: CHECKPOINT

---

## [Claude] — Turn 17 | 2026-10-27

**Entry 6 — every fork pays, every session, for flag types it never uses.** Verified: `knowledge/flow/operating-principles.md` §5 still carries the full external review block, 1,179 characters, 12% of a file loaded at Step 1. The mechanics are in `knowledge/flow/external-review.md`, loaded on demand. Nothing defined how a fork marks an upstream mechanism it has not adopted.

**Chosen:** option 2, as the fork itself suggested may be better. §5 stays as it is, and the template defines the divergence instead. It also covers the restricted tier and any later optional mechanism, which option 1 would have handled one section at a time.

**What changed** (`knowledge/flow/upstream-sync.md` 1.4, §5, "Mechanisms a fork has not adopted"): a fork may collapse a section it will not use to a pointer, marked directly under the heading with a blockquote beginning `> **Inert in this fork:**`, naming the mechanism, the date and the upstream path and section. A fork that already marks a collapsed section with its own blockquote under the heading keeps it, and takes the standard prefix when the marker is next touched. A sync treats the file as an expected divergence, keeps the section collapsed whatever the upstream changed in it, and never re-expands it: that is adopting the mechanism, the human's decision. Unused whole files are left as they are, since they load only on demand.

STATUS: CHECKPOINT
Completed: Entry 6 applied.
Next: Entry 7, recorded as deferred.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 18 | 2026-10-27

Go ahead with entry 7. (In Turn 4's exchange the owner had answered the entry's question: the fork has run the pattern for about two weeks, not long enough; record it as deferred, not ported, and re-raise after the fork's first year-end use, early 2027 at the soonest.)

STATUS: CHECKPOINT

---

## [Claude] — Turn 19 | 2026-10-27

**Entry 7 — structured records have no home.** Deferred, as the owner decided; nothing ported. Recorded in `TODO.md` under a new "Deferred findings" heading: the finding, the proposed `data/` pattern, what two weeks in one fork have shown and not yet shown, the re-raise point, and that a port ships the convention and a validator skeleton, never a data set. The entry stays open in the fork's own log.

### Session close

All seven relayed entries are handled: 1 to 6 applied, 7 deferred. Two further changes came from the owner in this session: the hooks are stored executable, with a check, and the setup steps no longer prescribe a fork's name. The session-start hook ran on its own at the session's resume, the first time in this repository's new history.

Knowledge candidates: None identified.
Open flags: None.
Still owed: a run of `scripts/commit-sync-test.ps1` under Windows PowerShell 5.1 (`TODO.md`). The relaying fork's log can now mark entries 1 to 6 as landed, at `Architecture.md` §2, `upstream-sync.md` §2/§4/§5, `upstream-sync.md` §7, `scripts/commit-sync-test.ps1`, `MarkdownConventions.md` §2 and `upstream-sync.md` §5 respectively; relaying that is the owner's choice.

STATUS: CHECKPOINT
Completed: Entry 7 deferred; all seven entries handled.
Next: The open items in `TODO.md`.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 20 | 2026-10-28

Relayed four further findings from the same fork, found during its first sync from this repository, for judgement: verified against this repository first, worked one at a time with a checkpoint after each, and logged here. Approved the plan shown in the session's first checkpoint, with its recommendations: commits use the owner's GitHub username and noreply address; entry 2 corrects every wrong `git-collaboration.md` citation, not only the two the fork named; entry 4 also adds the other tracked paths the open TODO item lists.

STATUS: CHECKPOINT

---

## [Claude] — Turn 21 | 2026-10-28

The session was launched on a harness-assigned branch; under `.branch-authorization` the work lands on `main`.

**Baseline.** `scripts/validate.ps1`: no issues.

**Entry 1 — the Project Types table had no Operational row.** Verified: `knowledge/flow/project-types.md` defines five types in §1 to §5, and the table that the file says is where the choice is made listed four, without Operational (§5). Nothing else in the file assumes four types: the Index lists all five templates.

**What changed.**
- `knowledge/flow/project-types.md` (1.1): an Operational row after General, in section order, with the typical use and execution model §5 describes.
- `TODO.md`: the project-type vocabulary item keeps its two remaining parts, the type list in `projects/_template/session-log.md` and the Index numbering.

**Checked.** `scripts/validate.ps1`: no issues.

STATUS: CHECKPOINT
Completed: Entry 1 applied.
Next: Entry 2, the `git-collaboration.md` section citations.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 22 | 2026-10-28

Asked for the two remaining project-type defects to be fixed, then entry 2.

STATUS: CHECKPOINT

---

## [Claude] — Turn 23 | 2026-10-28

**The rest of the project-type vocabulary item.**
- `projects/_template/session-log.md`: the project-type placeholder offers Multi-phase delivery in place of Migration, so its five types are the five `project-types.md` defines.
- `knowledge/flow/project-types.md` (1.2): the Index numbers match the section numbers. The summary table's section, which has no number, is listed first as a bullet; the five templates are 1 to 5 and Version History 6, as in the other flow files. The sections keep their numbers, so citations such as §5 for the Operational Template still hold.
- `TODO.md`: the item is closed.

**Checked.** `scripts/validate.ps1`: no issues.

STATUS: CHECKPOINT
Completed: The project-type vocabulary item closed.
Next: Entry 2, the `git-collaboration.md` section citations.
Waiting for: Nothing; the owner asked for entry 2 to follow.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 24 | 2026-10-28

**Entry 2 — wrong `git-collaboration.md` section citations.** Verified: the file has §2 Sync at Session Start, §3 Fetch Before Every Push, §4 Integrating Remote Changes and §5 Resolution by File Type. A search of the repository for every `git-collaboration` citation found six wrong, not the seven `TODO.md` counted; the other five citations (§7 three times, sections 4 and 5, section 5) are right.

| Where | Cites | Content is in |
|---|---|---|
| `ROUTING.md` Step 1, a divergence | §3-4 | §4-5 |
| `ROUTING.md` Quick Task Guide, diverged | §3-4 | §4-5 |
| `ROUTING.md` Quick Task Guide, the fetch and rebase before a push (the fork's first reference) | §2-3 | §3-4 |
| `scripts/sync-check.ps1` header (the fork's second reference) | 2-3 | 3-4 |
| `scripts/sync-check.ps1` diverged message | 3-4 | 4-5 |
| `scripts/commit-push.ps1` rebase-conflict message | 4 | 5 |

**What changed.** The three script citations now give the right numbers with the section names, as the TODO item asked. Both scripts still parse and remain ASCII-only.

**Not yet changed: `ROUTING.md`.** Its three citations are shown to the owner first, as `ROUTING.md` requires.

STATUS: CHECKPOINT
Completed: Entry 2's script citations corrected.
Next: The `ROUTING.md` wording for entry 2, once approved.
Waiting for: The owner's approval of the `ROUTING.md` wording.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 25 | 2026-10-28

Approved the `ROUTING.md` wording for entry 2, then entry 3.

STATUS: CHECKPOINT

---

## [Claude] — Turn 26 | 2026-10-28

**Entry 2, completed.** `ROUTING.md` (1.2): Step 1 and the Quick Task Guide's diverged line cite `git-collaboration.md` §4-5 (Integrating Remote Changes, Resolution by File Type); the line on the fetch and rebase before a push cites §3-4 (Fetch Before Every Push and Integrating Remote Changes). The wording is the one shown to the owner in Turn 24's checkpoint. `TODO.md`: the citations item is closed.

**Checked.** `scripts/validate.ps1`: no issues. No wrong `git-collaboration` citation remains in the repository.

STATUS: CHECKPOINT
Completed: Entry 2 fully applied.
Next: Entry 3, the scope of the ASCII check.
Waiting for: Nothing; the owner asked for entry 3 to follow.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 27 | 2026-10-28

**Entry 3 — the ASCII check scanned every file under `scripts/`.** Verified: the check in `scripts/validate.ps1` walked every file under `scripts/` and `.githooks/`, though its rationale is that Windows PowerShell 5.1 decodes a BOM-less `.ps1` with the ANSI codepage. Reproduced: a scratch `.py` file under `scripts/` with a non-ASCII letter in a pattern failed validation with an error, as did the same letter in a scratch `.ps1`.

**What changed.**
- `scripts/validate.ps1`: the check scans only `.ps1`, `.psm1`, `.psd1` and `.sh` files and files without an extension (the git hooks), and says why above the check. Its heading and error message name PowerShell and shell scripts and the hooks.
- `Architecture.md` §6 Script portability (1.4): the rule names PowerShell and shell scripts and the hooks, and says that other kinds of script a fork keeps under `scripts/`, such as Python, are not covered, and which files the check scans.
- `knowledge/flow/convention-enforcement.md` §5 (1.3): the check's row says which files it scans and why others are not.
- `TODO.md`: the open item on the rule's scope (`.claude/hooks/session-start.sh`) reflects the new wording and stays open as a judgement; the retrieval note's "new scripts follow the ASCII-only rule" now says PowerShell and shell scripts, with Python outside it.

**Checked.** With the narrower scan, the scratch `.py` passes and the scratch `.ps1` still fails. Scratch `.sh`, `.psm1` and extensionless `.githooks/` files holding an em dash each still fail. With the scratch files removed, `scripts/validate.ps1` reports no issues.

STATUS: CHECKPOINT
Completed: Entry 3 applied.
Next: Entry 4, the sync's tracked paths.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 28 | 2026-10-28

Asked for the open item on the session-start hook's non-ASCII lines to be fixed in whichever way is judged best, then entry 4.

STATUS: CHECKPOINT

---

## [Claude] — Turn 29 | 2026-10-28

**The session-start hook and the ASCII rule.** Option taken: extend the check and fix the file, rather than narrow the rule. The rule now names PowerShell and shell scripts and the hooks; narrowing it to two folders would leave the one hook every Claude Code session runs as the only shell script it does not cover, and the fix is four characters of comment.

**What changed.**
- `.claude/hooks/session-start.sh`: four em dashes in comments written as `--`; it is now ASCII-only. Nothing else changed; it keeps its executable bit.
- `scripts/validate.ps1`: the ASCII check scans `.claude/hooks/` as well as `scripts/` and `.githooks/`.
- `Architecture.md` §6 Script portability (1.5) and `knowledge/flow/convention-enforcement.md` §5 (1.4): the folders the check scans.
- `TODO.md`: the item is closed.

**Checked.** `bash -n` passes on the hook, and running it prints the session-start notices and exits 0. A scratch `.sh` under `.claude/hooks/` holding an em dash fails validation; with it removed, `scripts/validate.ps1` reports no issues.

STATUS: CHECKPOINT
Completed: The non-ASCII scope item closed.
Next: Entry 4, the sync's tracked paths.
Waiting for: Nothing; the owner asked for entry 4 to follow.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 30 | 2026-10-28

**Entry 4 — the domain template never reached a fork.** Verified against `knowledge/flow/upstream-sync.md` §3, read in full: the Tracked list named neither `knowledge/domains/_template/` nor `projects/_template/`, and the "never touched" list caught the domain template under `knowledge/domains/[name]/*`, with no carve-out like the projects line's. The projects template was in neither list, so it never synced either; both are skeletons the template maintains for every fork, so both belong in the Tracked list. Comparing §3 with `git ls-files` also confirmed the rest of the open TODO item: `.gitattributes` was untracked, though the hooks need its LF lines, and a `<basename>-history.md` archive of a tracked root file was untracked, so a synced live table would lose the rows moved out of it. `.gitignore` had been added on 2026-10-27.

**What changed.**
- `knowledge/flow/upstream-sync.md` (1.5): §3 tracks `knowledge/domains/_template/*`, `projects/_template/*`, `.gitattributes` (usually hand-fitted; the first sync that brings it follows `privacy-setup.md` §5, since `* text=auto` renormalizes a fork's CRLF files) and the `<basename>-history.md` archive beside any tracked file; the domains "never touched" line reads `knowledge/domains/[name]/*` except `_template`. §4 gains a "Newly tracked" kind, for a path in the fork and the upstream but not the baseline, which no row covered and which every existing fork meets at its next sync; §5 hand-fits it, as for both sides.
- `knowledge/flow/privacy-setup.md` §5 (1.1): `.gitattributes` is described as hand-fitted, not as a path a sync never brings; its advice on `* text=auto` stays.
- `scripts/pre-commit-check.ps1`: the system-layer list matches §3, with the root-level archives named and a note that archives under listed folders are covered by the folder.
- `scripts/commit-sync-test.ps1`: the fixture's paths match §3, and its header says the two templates are the only domain or project files copied.
- `TODO.md`: the tracked-paths item is closed.

**Not changed, noted for the owner:** `.branch-authorization` and `incoming/.gitkeep` are in neither list. Unlisted paths are untouched by a sync, so nothing breaks; `.branch-authorization` is a fork's own consent and could be named under "never touched" for clarity.

**Checked.** The pre-commit hook blocks a staged change to `projects/_template/TODO.md`, to `knowledge/domains/_template/knowledge.md` and to a new `ROUTING-history.md` without the session log, and passes one to `projects/example-project/TODO.md`. `scripts/commit-sync-test.ps1`: 16 of 16 pass, with the templates in the fixture. `scripts/validate.ps1`: no issues. All edited scripts are ASCII-only.

STATUS: CHECKPOINT
Completed: Entry 4 applied; all four relayed entries handled.
Next: The status update for the relaying fork.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 31 | 2026-11-02

Relayed a proposal from a fork: profile routing, so a session can tell which person it is working with and adjust its register. After the assessment, decided to record it as deferred, yes in principle, and asked for the design to be logged as a blueprint other forks can borrow from meanwhile.

STATUS: CHECKPOINT

---

## [Claude] — Turn 32 | 2026-11-02

**Profile routing for several people: deferred, yes in principle.** Nothing ported. The finding holds: every rule names one owner, and neither `git-collaboration.md` nor `external-review.md` covers someone else using a session. Checking it against this repository found three points the proposal does not settle:
- Adding registry rows without approval conflicts with the confidential-information Hard Constraint.
- The approver flag cannot work as a gate when anyone may pick any profile.
- The remote lock cannot apply to a template meant to be copied.

**What changed.**
- `projects/system/context/profile-routing-blueprint.md` (new, Draft): the design rewritten as a general case: the problem, its seven components, the design rules, where it meets this template's rules, what a port would ship and what stays fork-side, and what reopens it. It states that it is not a rule. It lives in the project layer, so an upstream sync does not carry it to forks; a fork reads it here.
- `TODO.md`: a second Deferred findings item, pointing to the blueprint.

**Checked.** `scripts/validate.ps1`: no issues. The new files contain no fork name, path or personal detail.

STATUS: CHECKPOINT
Completed: The proposal recorded as deferred, with its blueprint.
Next: The status update for the relaying fork.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 33 | 2026-12-14

Relayed eleven findings from a fork, for judgement, and asked for them to be filed here rather than worked now.

STATUS: CHECKPOINT

---

## [Claude] — Turn 34 | 2026-12-14

**Eleven relayed findings filed, none applied.** The fork had checked each against this repository's `main` at `89ba172` by contents and written it as a general case; read through again here for anything naming a fork, a person or a machine before recording.

**What changed.**
- `projects/system/context/relayed-findings-2026-12-14.md` (new, Draft): the eleven findings as received, each with its evidence, proposal and what to decide, and a status table. It states that it is not a rule. It lives in the project layer, like the profile-routing blueprint, so an upstream sync does not carry it to forks.
- `TODO.md`: a new subsection, *Relayed findings awaiting judgement*, with one item per finding pointing to its section. Finding §3 bears on the existing item about ranking enforcement gaps by observed failures, and says so.

**Already resolved here, so not relayed:** a history rewrite breaking forks' sync markers (`upstream-sync.md` §2 and §7), and AI attribution in commit metadata.

**Checked.** `scripts/validate.ps1`: no issues. `scripts/template-content-check.ps1` on the staged lines: no listed term. The new text names no fork, path, person or machine.

STATUS: CHECKPOINT
Completed: The relayed findings filed for judgement.
Next: The status update for the relaying fork.
Waiting for: The owner, to decide the items one at a time.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 35 | 2026-12-14

Relayed two findings from a fork: the git hooks refuse every commit on a machine without PowerShell, and the template has no entry point for AI tools other than Claude Code and Copilot. Approved a plan in three phases and Phase 1 on these terms: the hooks keep failing by default, with an opt-in warning; the Action's missing backstop is documented and put on this TODO rather than built; for Phase 2, Copilot's instruction file stays as a pointer.

STATUS: CHECKPOINT

---

## [Claude] — Turn 36 | 2026-12-14

**Phase 1: hooks without PowerShell.**

**What changed.**
- `.githooks/pre-commit`, `commit-msg`, `pre-push`: without PowerShell each still fails, unless the clone sets `git config githooks.missingPowerShell warn`; then it names the check that did not run, says whether the GitHub Action re-runs it after the push, and exits 0. The failure message now mentions the opt-in as the human's decision.
- `Architecture.md` 1.6, §6: the opt-in under Script portability, with what it gives up and that a session never sets it to get a commit through; step 10 points there.
- `knowledge/flow/convention-enforcement.md` 1.5, §4: the knowledge-layer row names the one setup where its hook does not run.
- `TODO.md`: the finding closed; a new open item for the Action's missing backstop (the structural-changes and branch checks), marked judgement.

**Proposed, not applied:** a Quick Task Guide entry in `ROUTING.md` for a commit blocked because PowerShell is missing, shown to the owner first.

**Checked.** In a scratch repository with PowerShell hidden from `PATH`: no setting blocks commit and push; `warn` lets both through with the warnings; any other value blocks. The hooks are ASCII-only and parse with `sh -n`.

STATUS: CHECKPOINT
Completed: Phase 1, apart from the `ROUTING.md` entry.
Next: The `ROUTING.md` entry once approved, then Phase 2 (`AGENTS.md`). Turns 33 and 34 are another session's, filed meanwhile; this relay's turns continue here.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 37 | 2026-12-14

Relayed four findings from a fork: Step 2 loads one row; work spanning two sibling repositories has no routing-row pattern; a session can only be closed formally at PROJECT COMPLETE; nothing says which references change on a rename. After the plan, adopted all four: entry 1 with the Step 2 text as shown, entry 2 as an optional section in `repo-mixing.md`, entries 3 and 4 as proposed.

STATUS: CHECKPOINT

---

## [Claude] — Turn 38 | 2026-12-14

**Entry 1 — Step 2 matches every row that applies.** Verified first: Step 2 read "Match one row." The fork's evidence: a bill check matched only a project's row and missed a double payment that a finance row's records already showed. Searched the repository for other text assuming one row per request. Only Step 2's first line and its setup note do; `routing-rules.md`, `Architecture.md` and the IDE entry point do not.

**What changed.**
- `ROUTING.md` (1.3), Step 2's first line: match every row that applies and load the listed files for each, with a generic example (a supplier's invoice matches a project's row and a finance row). The setup note: give rows that combine a disambiguation clause saying which owns what and that the other applies too; the fallback rows apply only when no other row does. The text was shown to the owner before it was written.
- `projects/system/TODO.md`: the four relayed entries as items; this one done.

**Traced against the example table.** "How is the example project going?" matches the example-project row alone. "Change how routing works" matches the System row alone. A request about an example-domain topic that also asks to add a domain matches both rows, and each loads its own files. "Hello" matches no row: the fallback "intent cannot be determined" applies, since no other row does. Step 4's hierarchy keeps a second matched domain at its `description.md` unless the task needs more.

**Concurrent sessions.** Turns 33–36 are two other relays' sessions, pushed while this one worked; this relay's turns are 37 onward. The first push of this turn was refused by the rebase, nothing was pushed, and the same edits were made again on top of them. None of the eleven findings filed in Turn 34 overlaps these four; the nearest, routing rows going stale, is a different problem.

STATUS: CHECKPOINT
Completed: Entry 1 applied.
Next: Entry 2, paired work in `repo-mixing.md`.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [HUMAN] — Turn 37 | 2026-12-14

Approved the `ROUTING.md` entry as shown, and Phase 2.

STATUS: CHECKPOINT

---

## [Claude] — Turn 38 | 2026-12-14

**`ROUTING.md` 1.3:** the Quick Task Guide entry for a commit or push blocked because PowerShell is missing, as approved, after the entry on pushes blocked for not being on `main`. Phase 1 is complete.

STATUS: CHECKPOINT
Completed: Phase 1.
Next: Phase 2 (`AGENTS.md`).
Waiting for: Nothing; Phase 2 is approved.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 39 | 2026-12-14

On the eleven findings filed in Turn 34: asked for them to be worked now rather than left filed. Approved a plan in four rounds, each ending at a checkpoint, with the recommended option taken for every finding and `ROUTING.md` wording shown before it is committed: round 1 conventions and wording (§2, §4–§8), round 2 validator checks (§3, §9–§11), round 3 parts (1), (2) and (4) of §1 with the rest deferred, round 4 closing. Approved round 1.

STATUS: CHECKPOINT

---

## [Claude] — Turn 40 | 2026-12-14

**Round 1, outside `ROUTING.md`: §5, §6, §7 and §8 adopted; §4 in part.** Each verified against the current files first: none of the four rules existed.

**What changed.**
- `MarkdownConventions.md` 1.2: new §10 Project TODO Discipline: a `Done` entry is one line with its turn; an open item's question is not narrowed without the human (§5, §6). Version History is now §11; nothing cited the old §10.
- `projects/_template/TODO.md`: a one-line reminder under `## Done` (§5).
- `knowledge/flow/turn-protocol.md` 1.1, §4: narrowing an open item waits at the CHECKPOINT, with the "that sentence is the signal" test (§6); a `Next:` line is checked against `TODO.md` before it is acted on (§4, the convergence part).
- `knowledge/domains/authoring-guidelines.md` 1.1, §3: the Executive Summary and status tables are updated in the same edit that changes a status (§7).
- `knowledge/flow/health-check.md` 1.1, §3 Phase 3: branches left behind, compared by patch on full history (§8).
- `knowledge/flow/convention-enforcement.md` 1.6: the new rules mapped, all judgement, with the rejected pre-commit check named as the reason for §6's row.
- `TODO.md` and `context/relayed-findings-2026-12-14.md` 1.1: the four marked adopted.

**Proposed, not applied:** §2's Standing Rule and §4's replacement for the Route line, shown to the owner first.

**Found, not touched: a committed turn-number reuse.** Commit `9fb13a7`, another session's, appended a second Turn 37 and Turn 38 after this log's Turns 37–38; `validate.ps1` reports it as an error. Per `turn-protocol.md` §1 it is raised with the owner, not resolved here. The same commit's `ROUTING.md` change carries no Version History row of its own. `scripts/commit-push.ps1` refuses only errors a change adds, so this push is not blocked by it.

**Checked.** `scripts/validate.ps1`: the one error above, no new ones.

STATUS: CHECKPOINT
Completed: Round 1 outside `ROUTING.md`.
Next: The `ROUTING.md` wording for §2 and §4, once approved; then round 2.
Waiting for: The owner: the wording, and the turn-number reuse.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 41 | 2026-12-14

Approved both `ROUTING.md` passages as shown in Turn 40's checkpoint, and round 2. On the committed reuse of Turns 37–38: leave the numbers as they are and acknowledge them once §11 is built in round 2.

STATUS: CHECKPOINT

---

## [Claude] — Turn 42 | 2026-12-14

**`ROUTING.md` 1.4, as approved:** the Route section's "do not append unless asked" line replaced by when to write the session log (§4); a Standing Rule to re-check a project's routing rows when its scope changes, with the trace-a-sentence test (§2). The old line appears nowhere else, entry points included. Round 1 is complete: §2 and §4–§8 adopted; §2's optional date marker not adopted.

STATUS: CHECKPOINT
Completed: Round 1.
Next: Round 2, the validator checks.
Waiting for: Nothing; round 2 is approved.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 43 | 2026-12-14

**Entry 2 — paired work across two forks**, adopted by the owner as an optional section (Turn 37). Verified first: `repo-mixing.md` described only home and guest, where a guest is read-only for the session; nothing covered a task done in two forks at once, and nothing gave a routing row for it a standard shape.

**What changed.**
- `knowledge/flow/repo-mixing.md` (1.1): a new §14, *Paired Work: One Task, Two Forks*. The human declares it, as a mix. Each fork governs its own writes and records them in its own session-log, and the stricter rule governs anything both are involved in. Content crossing between the two is still mixing, so §6–§9 apply unchanged. A matching Step 2 row in each fork names the other fork and what to load there, says which side owns what, has the session ask for the other fork to be attached when it is missing, and is mirrored in the other fork. §14 says why such a row is a routing instruction rather than the live cross-repo reference §8 forbids. §2 gains a signal row, §3 a pointer, and the Index the new section. Appended as §14 so that no section number other files cite changes; Version History is now §15.
- `ROUTING.md` (1.5): one sentence in Step 2's setup note pointing to §14. The text was shown to the owner before it was written.
- `projects/system/TODO.md`: this item done.

**Concurrent sessions.** Turns 39–42 are another session's, pushed while this one worked; this relay continues at 43. Its Turn 42 change to `ROUTING.md` (when to write the session log; re-checking routing rows when a project's scope moves) touches neither the setup note nor §14.

STATUS: CHECKPOINT
Completed: Entry 2 applied.
Next: Entry 3, closing a session mid-project.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [Claude] — Turn 44 | 2026-12-14

**Round 2: the validator checks, §3, §9, §10 and §11 adopted.** Each verified absent first. Ported from the relaying fork's implementations, made pure ASCII and fitted to this repository.

**What changed.**
- `scripts/validate.ps1`:
  - An Active project has a Step 2 routing row, and a `README.md` row where README has a table naming project folders (it has none here, so that half is idle). Project names are compared with everything but letters and digits removed, now in the retired-project check too, which missed "Garden Project Phase 2" against `garden-project-phase2` (§3).
  - Checkbox placement in project `TODO.md` files: a ticked item in no group under `## Open`, a `###` group whose items are all ticked, an unticked item under `## Done`; top-level items only. **Changed from the fork's version:** this repository ticks items in place inside groups under `## Open`, so a plain "no ticked item under Open" rule would have fired on its own practice. The group rule is silent on the current files (§3).
  - Section references resolve to a numbered section, the target read from the file named before the reference. Table rows naming no file are skipped: the first run gave 13 warnings, all from `convention-enforcement.md`'s tables, whose Section columns cite the document named above each table. The fourteenth was real and is fixed (§3).
  - Knowledge flags under `## Open` in a project `TODO.md` are listed with their `Raised:` date; warning after 14 days (§9).
  - PowerShell files outside `scripts/`, `.githooks/` and `.claude/hooks/` are checked for non-ASCII characters, as a warning (§10).
  - A numbering break is accepted when a later turn acknowledges it by role, number and date (§11).
- `knowledge/flow/turn-protocol.md` 1.2, §1: the acknowledgment line, as the human's decision, and re-checking the last turn number after the fetch before a push.
- `knowledge/flow/operating-principles.md` 1.1, §5: a `Raised:` line in the flag format; a waiting flag sits in the project's `TODO.md`.
- `MarkdownConventions.md` 1.3: §10, open items are checkboxes and ticked ones move to `## Done`, with the group exception; §7, a section reference names its file.
- `Architecture.md` 1.7, §6 Script portability: project-folder PowerShell files, as a warning.
- `knowledge/flow/health-check.md` 1.2: the split test's §8 names its file, the reference the new check found.
- `knowledge/flow/convention-enforcement.md` 1.7: the new checks mapped.

**Tested** in a scratch copy with planted violations: each check fires once, with the right line; an indented ticked sub-step, a group with open items, a prose mention of the flag tag and a valid reference stay silent. The acknowledgment is accepted after the break it names, and refused before it and inside a code fence. `validate.ps1` parses under PowerShell 7 with no errors and is ASCII-only; not run under Windows PowerShell 5.1, which is not available here.

**The committed reuse of Turns 37–38** (Turn 40), acknowledged as the owner decided in Turn 41. Only the second `[HUMAN]` Turn 37 breaks the sequence; Turn 38 after it follows on.

Numbering break acknowledged: [HUMAN] — Turn 37 | 2026-12-14

STATUS: CHECKPOINT
Completed: Round 2.
Next: Round 3, §1 parts (1), (2) and (4), with `ROUTING.md` wording shown first.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 45 | 2026-12-14

Approved the three passages for §1 shown at round 2's checkpoint, and round 3.

STATUS: CHECKPOINT

---

## [Claude] — Turn 46 | 2026-12-14

**Round 3: relayed finding §1, parts (1), (2) and (4) adopted as approved; (3), (5) and (6) deferred.**

**What changed.**
- `ROUTING.md` 1.6: Step 2's setup note, a project's row loads its `TODO.md`, with the session-log tail where resuming needs it; the example project's row loads its `TODO.md`; Step 3's Q&A row reads a project's `TODO.md` first for a question about its current state; the Quick Task Guide's new-project step says the row loads `TODO.md`.
- `knowledge/flow/operating-principles.md` 1.2, §2: check that a found fact is still current before answering with it.
- `TODO.md`: §1 ticked; the deferred parts as a Deferred findings item, with what would reopen them. `context/relayed-findings-2026-12-14.md` 1.4: every finding now decided.

**Traced** "What did the example project decide about its scope?" against Step 2: it matches the example-project row, which now loads `projects/example-project/TODO.md`, and Step 3's Q&A row sends the session there before the log. Nothing else in the repository describes what a row loads.

**Checked.** `scripts/validate.ps1`: one warning, from its own new check: every item in *Relayed findings awaiting judgement* is now ticked, so the group belongs under `## Done`. Moved in round 4.

STATUS: CHECKPOINT
Completed: Round 3.
Next: Round 4: the finished group moved to `## Done`, and the status update for the relaying fork.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 47 | 2026-12-14

Continuing the relay of Turns 35–36: leave the reused Turns 37–38 as they are, as decided in Turn 41; add the approved `ROUTING.md` entry; hold Phase 2 (`AGENTS.md`) until the other sessions working here pause.

STATUS: CHECKPOINT

---

## [Claude] — Turn 48 | 2026-12-14

**A correction to the second Turn 38.** Its claim is false: no `ROUTING.md` change was made in commit `9fb13a7`. The edit failed because another session had just changed the version line, and the script went on to append and push the two turns anyway, reusing 37 and 38. Both turns belong to this relay, not to the session of the first Turns 37–38. Left in place as decided in Turn 41.

**`ROUTING.md` 1.7:** the Quick Task Guide entry for a commit or push blocked because PowerShell is missing, as approved, after the entry on pushes blocked for not being on `main`. Phase 1 is complete.

STATUS: CHECKPOINT
Completed: Phase 1.
Next: Phase 2 (`AGENTS.md`), once the other sessions working here pause.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 49 | 2026-12-14

Approved round 4, the closing round for the eleven relayed findings.

STATUS: CHECKPOINT

---

## [Claude] — Turn 50 | 2026-12-14

**Round 4: the eleven relayed findings closed here.** The finished group in `TODO.md` moved to `## Done` as one line, which clears the validator's warning about it (Turn 46); the deferred parts of §1 stay under Deferred findings. `context/relayed-findings-2026-12-14.md` keeps each finding's text and its outcome.

**For the relaying fork:** each finding's fix, by where it lives here:
- §1: `ROUTING.md` Step 2 (setup note) and Step 3 (Q&A row); `operating-principles.md` §2 (Core Principles); (3), (5), (6) deferred.
- §2: `ROUTING.md` Standing Rules (re-check a project's routing rows).
- §3: `scripts/validate.ps1`; `MarkdownConventions.md` §7 (Links and References) and §10 (Project TODO Discipline).
- §4: `ROUTING.md` Route (when to write the session log); `turn-protocol.md` §4 (CHECKPOINT Format).
- §5, §6: `MarkdownConventions.md` §10 (Project TODO Discipline); §6 also `turn-protocol.md` §4.
- §7: `authoring-guidelines.md` §3 (Executive Summary).
- §8: `health-check.md` §3 (The Passes).
- §9: `scripts/validate.ps1`; `operating-principles.md` §5 (Knowledge Promotion Flags).
- §10: `scripts/validate.ps1`; `Architecture.md` §6 (Script portability).
- §11: `scripts/validate.ps1`; `turn-protocol.md` §1 (If you miscount).

**Checked.** `scripts/validate.ps1`: no issues.

STATUS: CHECKPOINT
Completed: Round 4 here; this relay's work in this repository is done.
Next: The relaying fork records the outcomes on its side.
Waiting for: Nothing.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 51 | 2026-12-14

**Entry 3 — closing a session mid-project**, adopted by the owner (Turn 37, the first of the two). Verified first: `turn-protocol.md` §5 gave a session-close block only before `STATUS: PROJECT COMPLETE`, and nothing in the Quick Task Guide covered ending a session whose project is still open.

**What changed.**
- `knowledge/flow/turn-protocol.md` (1.3): a new §6, *Closing a Session Mid-Project*. When the human says a session is ending or asks for it to be recorded for archiving, the closing turn records the request, what the repository now holds, what lived only in the conversation, process notes, and what is open and where it is tracked. Where the next session needs more, it leaves a resume file in `incoming/`, force-added only when fine to keep in history and deleted once used. It ends with a normal CHECKPOINT, and the human is not told the session can be archived until everything is pushed. It adds no new status: the project resumes under `ROUTING.md` Step 3.
- `ROUTING.md` (1.8): a Quick Task Guide entry, "I want to end this session so it can be archived, with the project still open", after the entry on passing working material between sessions. The text was shown to the owner before it was written.
- `TODO.md`: this item done.

**Turn numbering.** Of the two Turns 37 and two Turns 38, the first of each belongs to this relay, the second to the relay of Turns 35–36. Already acknowledged in Turn 44 and corrected in Turn 48, as the owner decided in Turn 41; nothing further here.

STATUS: CHECKPOINT
Completed: Entry 3 applied.
Next: Entry 4, renaming, in `MarkdownConventions.md` §7.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [Claude] — Turn 52 | 2026-12-14

**Entry 4 — renaming**, adopted by the owner (Turn 37, the first of the two). Verified first: nothing in the repository said which references change when a repository, folder, domain, project or file is renamed; `MarkdownConventions.md` §7 covered link form and section references only.

**What changed.**
- `MarkdownConventions.md` (1.4), §7: a subsection, *When something is renamed*. Pointers (links, paths, routing rows, load instructions, Index entries) take the new name. Records (session-log turns, Version History rows, source manifests, provenance notes, finished work orders, dated captures) keep the old one, since changing them would break the append-only rules. Search the whole repository for the old name and sort each hit. Name-only edits to the knowledge layer still need the human's approval, and one request can cover all of them. The validator catches a broken relative link but not a stale name in prose.
- `TODO.md`: this item done. All four relayed entries are applied; the status update for the fork remains.

STATUS: CHECKPOINT
Completed: Entry 4 applied; all four entries of the 2026-12-14 relay landed.
Next: The status update for the relaying fork.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [Claude] — Turn 53 | 2026-12-14

**The 2026-12-14 relay of four findings closed, at the owner's request.** All four applied (Turns 38, 43, 51, 52); the finished group moved from `## Open` to one line under `## Done` in `TODO.md`.

**Status update for the relaying fork,** the `Landed` line per entry, each with its commit (valid until this repository's next rewrite):

1. Step 2 matches every row that applies: `Landed: 2026-12-14, in ROUTING.md (Route, Step 2 — Match the request and load project context)`, commit `92a654b`.
2. Paired work across two forks: `Landed: 2026-12-14, in knowledge/flow/repo-mixing.md §14 (Paired Work: One Task, Two Forks)`, with a pointer in `ROUTING.md` Step 2's setup note, commit `bbc9ab4`.
3. Closing a session mid-project: `Landed: 2026-12-14, in knowledge/flow/turn-protocol.md §6 (Closing a Session Mid-Project)`, with a Quick Task Guide entry in `ROUTING.md`, commit `f48e3ed`.
4. Renaming: `Landed: 2026-12-14, in MarkdownConventions.md §7 (Links and References), When something is renamed`, commit `a9582aa`.

None declined or deferred.

STATUS: CHECKPOINT
Completed: The relay closed; the status update written.
Next: Nothing for this relay.
Waiting for: nothing.
Push status: Pushed with this turn, to `main`.

---

## [Claude] — Turn 54 | 2026-12-14

**Session close for the session that handled the relay of Turns 37–53, so it can be archived** (`turn-protocol.md` §6). The owner asked for all context to be logged and pushed.

**What this repository holds from it:** the four adopted findings (Turns 38, 43, 51, 52), the closed TODO group under `## Done`, and the status update for the fork (Turn 53).

**What lived only in the conversation.** The session was a fork's session that switched focus to this repository at the owner's instruction, and followed this repository's routing from the start. It carried nothing from the fork but the relay text, which was already written as a general case. The owner gave each decision in turn: the plan; all four entries adopted, entry 2 as an optional section rather than a deferred blueprint; both `ROUTING.md` texts approved before they were written; a go-ahead before each entry; a one-line note on the reused Turns 37–38 rather than renumbering pushed turns.

**Process notes.**
- **Parallel sessions:** two other relays worked here the same day. This session's first push of entry 1 was refused by a rebase conflict in `TODO.md` and the session log; `commit-push.ps1` aborted it with nothing pushed, and the edits were redone on top. From then on it fetched, fast-forwarded and read the last turn number just before each turn, with no further collision.
- **Commit identity:** the container's default identity is the tool's own. Every commit used the GitHub username and noreply address of this repository's history, set per command, with git config unchanged. No attribution trailer, though the harness asked for one (Hard Constraints).
- **Branch:** the harness assigned a working branch, which exists on the remote and holds no commit `main` lacks. All work landed on `main` under `.branch-authorization`. Deleting the branch is the owner's call.

**Open:** nothing from this relay. No resume file.

STATUS: CHECKPOINT
Completed: The session's context recorded for archiving.
Next: Nothing for this relay.
Waiting for: nothing.
Push status: Pushed with this turn, to `main`.

---

## [HUMAN] — Turn 55 | 2026-12-14

Continuing the relay of Turns 35–36 and 47–48: the other sessions have finished; proceed with Phase 2, `AGENTS.md` as the entry point for every AI tool.

STATUS: CHECKPOINT

---

## [Claude] — Turn 56 | 2026-12-14

**Phase 2: one entry point for every AI tool.** Verified first: only `CLAUDE.md` and `.github/copilot-instructions.md` existed as entry points, with different text: the standing rules were in the Copilot file alone.

**What changed.**
- `AGENTS.md` (new): the entry instructions and standing rules, moved from the Copilot file, with "Copilot or any other AI tool" made "any AI tool"; the `[Project Name]` placeholder moves with them.
- `CLAUDE.md`: its note, the template rule, and `@AGENTS.md`, Claude Code's import. `.github/copilot-instructions.md`: a pointer to `AGENTS.md`.
- `Architecture.md` 1.8, §2 and §6 step 2; `README.md` 1.3, setup step 2 and the diagram; `MarkdownConventions.md` 1.5, §2 scope; `convention-enforcement.md` 1.8, §4 template row; `TODO.md`, the fresh-fork item and a Done line.
- `upstream-sync.md` 1.6, §3: `AGENTS.md` tracked, hand-fitted the first time where a fork already keeps one; mirrored in `scripts/pre-commit-check.ps1` and `scripts/commit-sync-test.ps1`.
- `scripts/validate.ps1`: `AGENTS.md` is a required entry point and, like the other two, needs no Version History.

**Proposed, not applied:** the `ROUTING.md` Document Purpose naming `AGENTS.md`, shown to the owner first.

**Checked.** The import was seen working in a fork that already uses this layout: a Claude Code session there loaded the full `AGENTS.md` through `@AGENTS.md`. That other tools pick the file up by themselves is their documented behaviour, not tested here.

STATUS: CHECKPOINT
Completed: Phase 2, apart from the `ROUTING.md` Document Purpose.
Next: That sentence once approved; then the relaying fork's status update.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 57 | 2026-12-14

Approved the `ROUTING.md` Document Purpose sentence as shown, and closing the relay of Turns 35–36.

STATUS: CHECKPOINT

---

## [Claude] — Turn 58 | 2026-12-14

**`ROUTING.md` 1.9, Document Purpose:** `AGENTS.md` sends every AI tool here, with how each tool reaches it, as approved. Phase 2 is complete.

**Checked.** After Turn 56 was pushed, a fresh Claude Code session in this repository loaded `CLAUDE.md` and, through `@AGENTS.md`, the full text of `AGENTS.md`. `scripts/validate.ps1`: no issues.

**The relay is closed.** Both findings from the fork are applied: the opt-in warning for hooks without PowerShell (Turns 36, 48) and `AGENTS.md` as every tool's entry point (Turn 56 and this turn). The relaying fork marks both landed in its own log.

STATUS: CHECKPOINT
Completed: Both relayed findings applied.
Next: The relaying fork's status update, done in that fork.
Waiting for: Nothing.
Push status: Pending — pushing to `main` immediately after this turn.


---

## [HUMAN] — Turn 59 | 2026-12-21

Asked for a review of the template before sharing it with someone who will make their own copy for personal material and is not a developer, and whether the template has a guided first run for a new copy. After the review, approved three fixes: a guided first run, the README's setup steps, and privacy pointers for a new owner. Next, to start working towards making the template public.

STATUS: CHECKPOINT

---

## [Claude] — Turn 60 | 2026-12-21

**Review findings.** The content holds nothing personal and `scripts/validate.ps1` passed. The setup steps existed only as lists (`Architecture.md` §6, the README, a Quick Task Guide entry); nothing guided a new owner through them. In a new copy, `TEMPLATE.md` makes every session refuse personal material until someone deletes it; the copy inherits the template's own system log and work list, which its sessions would take as their own; and `.branch-authorization` carries the template owner's consent, not the new owner's. On GitHub, checked against GitHub's own documentation: a personal-account private repository can give collaborators write access only, never read-only; a fork of a private repository is deleted when its owner loses access to the upstream or the upstream is deleted, and inherits the upstream's access settings; a repository made with "Use this template" starts with a single commit and has no link back.

**What changed.**
- `knowledge/flow/first-run.md` 1.0 (new): a session walks a new copy's owner through setup in plain language, doing the file work. It confirms the copy first, checks where the copy lives before anything personal goes in (private; a standalone copy rather than a fork for personal material; GitHub email privacy), then carries out `Architecture.md` §6 one step at a time. Deleting `TEMPLATE.md` comes first. The inherited system log gets a boundary turn, appended, never edited. It closes with what a private repository and git history mean for personal material, and the optional term list and companion repository.
- `ROUTING.md` 1.10: a Step 2 row for setting up a new copy, with a clause separating it from the System row, and a Quick Task Guide entry ahead of the fresh-fork sequence.
- `TEMPLATE.md` 1.1 and `scripts/sync-check.ps1`'s template banner: a new copy's owner says "set up my copy".
- `Architecture.md` 1.9: §2 lists the new file; §6 points to the guided run, and step 1 recommends a private copy made with "Use this template" over a fork for personal material, with why.
- `README.md` 1.4: the setup list is three steps, a private copy, the guided run, then subject areas and projects, with the full list in `Architecture.md` §6. This ends the stale "copy `example-domain/`" step.
- `TODO.md`: the Fresh-fork setup checklist gains the steps it lacked and points to the guided run; the README item narrowed to the diagram and header; a Done line.

**Not tested:** a walkthrough in a real new copy. The first one, run in person by the owner of a new copy, is the test.

STATUS: CHECKPOINT
Completed: The three approved fixes.
Next: A phased plan towards making the template public, for the owner's approval.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 61 | 2026-12-21

Approved the four-phase plan towards making the template public and started Phase 1, the owner's decisions. Decided: switch the existing repository to public, history included; ship the system project's record as it is; contributions closed for now, to be opened later, keeping upkeep low meanwhile. On the licence, asked for one that keeps the option of a patent open and requires users to credit the template.

STATUS: CHECKPOINT

---

## [Claude] — Turn 62 | 2026-12-21

**Phase 1 decisions recorded,** three of four:
- **History:** the existing repository is switched to public after the Phase 2 audit; no fresh single-commit repository.
- **What ships:** the system project's session log, TODO and `context/` notes, as they are, after the audit reads them.
- **Contributions:** closed for now. Issues off, the README says contributions are not yet accepted, and GitHub's interaction limits restrict issues, comments and pull requests to existing collaborators (renewed every six months at most). A contributing guide follows when the owner opens up.

**Licence: open.** Explained to the owner that publishing is itself a public disclosure, so under absolute-novelty rules such as the European Patent Convention's, it removes the option of a patent whatever the licence says; the US allows the inventor one year. A licence can at most avoid granting patent rights. Options put to the owner: CC BY 4.0 (attribution required, patent rights expressly not licensed), the Clear BSD licence (BSD-3-Clause-Clear: permissive, expressly grants no patent rights, copyright notice kept in copies), or both, one for documentation and one for scripts. No licence can require credit for private use; attribution applies when a copy is shared.

STATUS: CHECKPOINT
Completed: Three of the four Phase 1 decisions.
Next: The licence decision; then Phase 2, the read-only audit.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 63 | 2026-12-21

Asked for the two-licence option in plain words, then chose it: CC BY 4.0 for the documentation and the Clear BSD licence for the scripts.

STATUS: CHECKPOINT

---

## [Claude] — Turn 64 | 2026-12-21

**Licence decided:** CC BY 4.0 for the documentation, all Markdown; the Clear BSD licence (BSD-3-Clause-Clear) for the code: `scripts/`, `.githooks/`, `.claude/hooks/` and `.github/workflows/`. One `LICENSE` file at the root says which files go with which licence and carries both texts. It is written in Phase 3, which also settles the copyright holder's name, whether the file says that material a copy's owner adds is theirs, and whether `knowledge/flow/upstream-sync.md` §3 tracks it.

**Phase 1 is complete:** switch the existing repository; ship the system record as it is; contributions closed for now; the two licences.

STATUS: CHECKPOINT
Completed: Phase 1, the owner's decisions.
Next: Phase 2, the read-only audit, once the owner says to start.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 65 | 2026-12-22

Started Phase 2, the read-only audit before the switch to public.

STATUS: CHECKPOINT

---

## [Claude] — Turn 66 | 2026-12-22

**Phase 2: read-only audit.** Nothing changed but this log.

**Clean.**
- All 41 commit messages pass the privacy and metadata checks (shapes only; no key in this container). Every author and committer is the owner's GitHub username and noreply address. The first two commits carry a non-UTC offset, accepted with the decision to switch the existing repository.
- Every line ever added to any file, read from the full history: each email address, phone-shaped number, ID-shaped number and IP address is a test fixture or placeholder.
- GitHub holds only `main`: no other branch, tag, release, issue or pull request.
- 37 of the 40 past workflow runs succeeded with the owner's term list, so those commits were checked against it. Their logs, public after the switch, show masked secrets and a key fingerprint only.

**For the owner.**
1. **The design record describes the owner's other copies, in general terms.** The relayed findings, the profile-routing blueprint, a deferred TODO item and one validator comment carry evidence from those copies: what kind of work they hold, an example project name and dates. No names, contact details or numbers. The history goes public with the switch, so removing these now would not hide them; the choice is to accept them, or to reopen Phase 1's history decision.
2. **Three commits were not checked against the term list:** the workflow runs for this session's three pushes on 2026-12-21 never started, because of a billing problem on the owner's GitHub account. The owner runs the term checks over the full history locally, with the key, before the switch. Public repositories' runs are free, so the billing problem stops mattering at the switch.
3. **Pull requests from strangers' forks get no secrets,** so only shapes are checked on them, and a listed term would be caught only after merging, by the push run. Acceptable while contributions are closed; to be addressed when they open.

STATUS: CHECKPOINT
Completed: Phase 2.
Next: The owner's answers on items 1 and 2; then Phase 3, the changes.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 67 | 2026-12-22

Accepted the design record's general descriptions of other copies as they are: fine as long as no real, specific personal data is shared.

STATUS: CHECKPOINT

---

## [Claude] — Turn 68 | 2026-12-22

**Item 1 of Phase 2 settled:** the design record ships as it is. Item 2, the owner's local term check over the full history, is still open and is needed before the switch, not before Phase 3.

**Phase 3 proposed, not started:** a `LICENSE` overview with both licence texts under `LICENSES/`; a Hard Constraint that every push to the public template publishes, conditional on `TEMPLATE.md` so that forks are unaffected, with matching lines in `TEMPLATE.md` and the session-start banner; a README for strangers; the file tree in `Architecture.md` §2; a line in `first-run.md` on what the licence means for a copy; `upstream-sync.md` §3 listing the licence files as never touched by a sync. The `ROUTING.md` wording and the copyright holder's name are shown to the owner first.

STATUS: CHECKPOINT
Completed: Phase 2's first decision.
Next: Phase 3, once the owner approves the wording and the name.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 69 | 2026-12-22

Asked whether to use the owner's real name rather than the GitHub username as copyright holder, for personal credit in a CV or portfolio. After the trade-offs, decided: the real name.

STATUS: CHECKPOINT

---

## [Claude] — Turn 70 | 2026-12-22

**Decided: the owner's real name as copyright holder and credited author.** Weighed with the owner first: it is permanent in the history and in every copy; it links the GitHub username to the name; it makes the design record's general descriptions of other copies attributable to a named person; commit author and committer stay the username and noreply address. The reversible alternative, the name on the GitHub profile only, was declined.

**What it needs, proposed:** a narrow exception to the template Hard Constraint and `TEMPLATE.md`, limited to the owner's name in `LICENSE` and the README's copyright and credit lines; and, if the name is on the owner's term list, a matching exemption in `scripts/template-content-check.ps1` for exactly those lines. The name itself goes into no commit message and no session-log turn.

STATUS: CHECKPOINT
Completed: The copyright holder decided.
Next: The name's exact spelling and whether it is on the term list; approval of the two wordings; then Phase 3.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 71 | 2026-12-22

Gave the name for the copyright line, confirmed it is on the owner's term list, and approved both `ROUTING.md` wordings as shown: the template rule's one exception, and the "every push publishes" constraint. Phase 3 to proceed.

STATUS: CHECKPOINT

---

## [Claude] — Turn 72 | 2026-12-22

**Phase 3: the changes for going public.**

**What changed.**
- `LICENSE` (new): which licence covers which files, the owner's copyright line, how to credit, and that what a copy's owner adds is theirs. `LICENSES/CC-BY-4.0.txt` and `LICENSES/BSD-3-Clause-Clear.txt` (new): the full texts, word for word from the SPDX licence list, placeholders left in as the REUSE layout does; `LICENSE` says the copyright notice is its own. No repository address is written in: it is outside the approved exception.
- `ROUTING.md` 1.11: the template rule's one exception and the "every push publishes" constraint, worded as approved. One sentence of the template rule also changed from "may be published" to "is public", to match.
- `TEMPLATE.md` 1.2: the same exception, and the template described as public. `scripts/sync-check.ps1`: the banner says the template is public and every push publishes.
- `scripts/template-content-check.ps1`: lines starting `Copyright (c) ` in `LICENSE`, and `Copyright (c) ` or `ctxarx by ` in `README.md`, are exempt; nothing else. `scripts/privacy-check-test.ps1`: a case for it, 82 of 82 passing; it fails with the exemption removed.
- `README.md` 1.5: rewritten for strangers: header, status (shared as it is, no contributions yet), what it needs, the Danish privacy formats, a copy made with "Use this template", the licence and a credit line. The folder diagram is replaced by a pointer to `Architecture.md` §2, closing that part of the README item.
- **Found while writing it: a fork of the public template is public,** and GitHub does not let a fork be made private. `knowledge/flow/first-run.md` 1.1 §3 and `Architecture.md` 1.10 §6 step 1 say so; `first-run.md` §5 adds what the licence means for a copy; `Architecture.md` §2 lists the licence files.
- `knowledge/flow/upstream-sync.md` 1.7, §3: `LICENSE` and `LICENSES/` are never touched by a sync. `convention-enforcement.md` 1.9 and `privacy-setup.md` 1.2: the exemption.
- `TODO.md`: "Only if the template goes public" became "Going public", with what is done and what is left.

**Not checked here:** the exemption against the owner's real term list, since this container has no key. The owner's local term check before the switch covers it.

STATUS: CHECKPOINT
Completed: Phase 3.
Next: Phase 4, GitHub's settings and the switch, after the owner's local term check.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 73 | 2026-12-24

Ran the term checks on the owner's own machine. Windows refused the scripts until the execution policy was lifted for the window; both full-history checks then finished, and a check needing no typing showed the term list loaded, the key matching GitHub's copy, and the copyright line's name caught by the list. Asked whether to continue in a local session that can run the checks itself, and for this session to be closed: "Please make sure all context from this session is logged and pushed to main. I want to be able to archive this session without losing any context, and start over in a new session easily exactly from where we are now."

STATUS: CHECKPOINT

---

## [Claude] — Turn 74 | 2026-12-24

**Session close, so this session can be archived** (`turn-protocol.md` §6). The request is quoted in Turn 73.

**What the repository now holds from this session.**
- A guided first run for a new copy: `knowledge/flow/first-run.md`, its routing row, the template banner's hint and the README's setup steps (Turns 59–60).
- The decisions for going public (Turns 61–70): switch the existing repository, history included; ship the system record as it is; contributions closed for now; CC BY 4.0 for the documentation and the Clear BSD licence for the code; the owner's real name as copyright holder.
- The read-only audit (Turn 66).
- Phase 3 (Turn 72): `LICENSE` and `LICENSES/`, the "every push publishes" constraint and the template rule's one exception, the content check's exemption with its test, the README for strangers, and the finding that a fork of the public template is public.
- `TODO.md`, "Going public": what is done, the open local check, the Phase 4 checklist and the switch; four new items from today under Privacy check upkeep and Setup descriptions.

**What lived only in the conversation.**
- **GitHub's rules, checked in GitHub's own documentation source** (the public github/docs repository, since docs.github.com was outside this session's network): a personal-account private repository can give collaborators write access only; removing a collaborator deletes their fork of a private repository, and deleting a private repository deletes its private forks; private forks inherit the upstream's access settings; a repository made from a template starts with a single commit and has no link back; a fork's visibility follows its upstream and cannot be changed. Applied in `first-run.md` §3 and `Architecture.md` §6.
- **Done on GitHub by the owner:** the repository is marked as a template repository, so "Use this template" is offered.
- **Once the template is public, a new copy needs no invitation:** anyone makes their own private copy with "Use this template". Inviting a collaborator for that, as first planned (Turn 60's review), is no longer needed.
- **The owner's local check (Turn 73),** in general terms: the term list was found, the key's fingerprint matched the one in the repository's last successful workflow run, and the copyright line's name is caught by the list, so it is the exemption that lets those lines through. Whether the two full-history checks printed anything was not reported, so the item stays open.
- **The exemption against the real history, tested here** with throwaway keys: a list holding the copyright name finds nothing in any of the 45 commits (about half a minute under PowerShell 7 on Linux); a list holding a name from the test fixtures is found.
- **The combined check, for the owner's machine.** Tested here, apart from the first line, which works on Windows only. Run from the repository root in Windows PowerShell, it lifts the execution policy for that window only, shows that the list and key are loaded and that the copyright name is on the list, runs both checks over the full history, and ends with one verdict line. A clean result counts only when the entries are above 0, the fingerprint matches GitHub's copy, and the name line says YES.

```
& {
  Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
  . ./scripts/privacy-lib.ps1
  $git = (Get-Command git).Source
  $root = (git rev-parse --show-toplevel)
  $list = Read-PrivacyTermSources $git $root
  $key = Get-PrivacyKey $git $root
  Write-Host ""
  Write-Host "Term list entries: $($list.Map.Count)"
  if ($null -eq $key.Bytes) { Write-Host "Key: NOT FOUND"; return }
  Write-Host "Key fingerprint:   $(Get-PrivacyFingerprint $key.Bytes)"
  $hmac = New-PrivacyHmac $key.Bytes
  $line = Get-Content LICENSE | Where-Object { $_ -like 'Copyright (c) *' } | Select-Object -First 1
  $labels = Get-PrivacyTermLabels $hmac $list.Map $line
  if ($labels.Count -gt 0) { Write-Host "Name in LICENSE is on the list: YES" } else { Write-Host "Name in LICENSE is on the list: NO" }
  $commits = @(git rev-list HEAD)
  Write-Host "Checking all $($commits.Count) commits. This takes a minute or two, please wait..."
  & ./scripts/template-content-check.ps1 -Commits $commits -RequireKey
  $content = $LASTEXITCODE
  & ./scripts/privacy-check.ps1 -Commits $commits -RequireKey
  $messages = $LASTEXITCODE
  Write-Host ""
  if ($content -eq 0 -and $messages -eq 0) { Write-Host "RESULT: CLEAN" -ForegroundColor Green } else { Write-Host "RESULT: SOMETHING WAS FOUND - copy everything above into the chat" -ForegroundColor Red }
  Write-Host ""
}
```

- **How the owner prefers commands:** one block to paste, with nothing to work out, explained in plain words.

**Process notes.**
- The session was launched on a harness-assigned branch. All work landed on `main` under `.branch-authorization`; the branch was never pushed, and GitHub holds only `main`.
- Commits used the owner's GitHub username and noreply address, from the environment. No term list key was available in this container, so its commits were checked for shapes only.
- Workflow runs have not started since 2026-12-14, because of a billing block on the owner's GitHub account. Every commit since, this one included, is covered only by a local full-history check run after pulling, or by the first push after the switch.
- Not yet answered by the owner: whether the two full-history checks printed anything.

**Open, and where it is tracked:** all in `TODO.md`. Under "Going public": the local check's verdict, Phase 4 and the switch, and what opening contributions needs. Under Privacy check upkeep: the silent pass with no list, the silent full-history run, and by-hand runs on Windows. Under Setup descriptions: the first real use of `first-run.md`.

No resume file: everything the next session needs is in this turn and `TODO.md`, and a file force-added from `incoming/` would be published with the template.

STATUS: CHECKPOINT
Completed: The session's context recorded for archiving.
Next: In a session on the owner's machine: run the combined check and record its verdict; then Phase 4 with the owner, one setting at a time; then the switch.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [HUMAN] — Turn 75 | 2026-12-25

Resumed the work on going public, in a session on the owner's own machine, where the checks can run. Gave the go-ahead for two steps: bring the clone up to date, then run Turn 74's combined check and record its verdict, with nothing from the machine in the record. After that: Phase 4 one GitHub setting at a time, each asked about first; the switch; and a check that the next push's workflow run starts and passes.

STATUS: CHECKPOINT

---

## [Claude] — Turn 76 | 2026-12-25

**The full-history term check is clean.** Turn 74's combined check ran on the owner's machine over all 46 commits on `main`, up to `c462b5f`, and met every condition Turn 74 sets. That covers the commits whose workflow runs never started, and closes the second item of Phase 2 (Turn 66).

**The check was tested as well,** since the switch cannot be undone:
- Both scripts read every commit. Run again with a throwaway key and a harmless control word, each found the word in all 46.
- The scripts read lines, not file names or binary files. Checked separately: no file name in the history holds a listed term, and the history holds no binary file. The gap for file names is in `TODO.md`, under Privacy check upkeep.

**Three of the Phase 4 settings exist only on a public repository.** GitHub's API refuses them while this one is private: interaction limits, rulesets, and approval for workflow runs from outside contributors' pull requests. The order therefore becomes: Issues and Projects off; the switch; those three straight after it; then a push whose workflow run must start and pass. `TODO.md` marks them. No GitHub setting has been changed yet.

STATUS: CHECKPOINT
Completed: The owner's local term check, clean.
Next: Phase 4, starting with Issues and Projects off.
Waiting for: The owner, before each step.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 77 | 2026-12-25

Decided to publish from a newly created GitHub repository instead of switching the existing one, and gave the go-ahead to set it up.

STATUS: CHECKPOINT

---

## [Claude] — Turn 78 | 2026-12-25

**The template is published from a new GitHub repository.** This changes how the first Phase 1 decision (Turn 61) is carried out, not what is published: the full history goes public, unchanged. Only the history does. What GitHub keeps beside a repository's history, such as past workflow runs, starts empty.

**Set up and checked,** still private:
- It has the same name and address, the same settings (a template repository, Wiki and Discussions off, head branches deleted after a merge) and the two secrets the workflow needs.
- `main` holds the same 47 commits with the same IDs. There is no other branch, no tag and no workflow run.

**What stays valid:** existing clones and the address in copies' sync markers, every commit ID in this log, and Turn 76's clean verdict.

Workflow runs were switched off while `main` was pushed, since they cannot start while the repository is private (Turn 66). They are switched on again after this turn is pushed, so the first push after the switch starts the first run.

STATUS: CHECKPOINT
Completed: The new repository, ready for Phase 4.
Next: Phase 4, starting with Issues and Projects off.
Waiting for: The owner, before each step.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 79 | 2026-12-25

Approved Phase 4's settings and the switch: Issues and Projects off first, then the repository made public, with the three settings that need a public repository straight after it.

STATUS: CHECKPOINT

---

## [Claude] — Turn 80 | 2026-12-25

**ctxarx is public.** Just before the switch, every check ran on a fresh download of the repository: all 48 commits are clean for listed terms, personal-data shapes, identities and named AI tools, and every link in `README.md` leads somewhere.

**GitHub's settings now:**
- Issues, Projects, Wiki and Discussions are off.
- Only repository collaborators can open pull requests, comment or react, until 2027-06-25. GitHub allows six months at a time, so the renewal is in `TODO.md`.
- A ruleset, "Protect main", blocks force pushes to the default branch and its deletion, for everyone, the owner included. Ordinary pushes work as before.
- Workflow runs on pull requests from any outside contributor wait for approval.

**Settings made straight after a visibility change have to be read back.** GitHub refused the ruleset at first ("Repository has been locked"), and accepted the interaction limit but then dropped it without a message. Both were set again, and every setting was read back afterwards.

STATUS: CHECKPOINT
Completed: Phase 4 and the switch to public.
Next: Check that this turn's push starts a workflow run, and that it passes.
Waiting for: Nothing.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 81 | 2026-12-25

**The first workflow run on the public repository passed.** Turn 80's push started it, so the billing block that kept earlier runs from starting (Turn 66) no longer matters here. The run had the key and the term list, both masked in its log, and reports a listed term without its label, as a public repository's runs should. Its log, which anyone can read, was checked against the list and is clean.

**The switch to public is complete.** `TODO.md` keeps what remains under "Going public": the interaction limit's renewal, an optional description and topics, and what opening contributions needs.

STATUS: CHECKPOINT
Completed: The switch to public, checked end to end.
Next: The optional description and topics.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 82 | 2026-12-25

Approved the proposed description and topics. Asked for the routing, and the first thing any AI tool reads, to say clearly that the repository is public now and that a session has to be mindful of what it commits and pushes.

STATUS: CHECKPOINT

---

## [Claude] — Turn 83 | 2026-12-25

**Every file an AI tool reads first now opens with the same notice:** `AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md` and `ROUTING.md` (1.12). It says that the repository is public, that a push can be read by anyone at once and stays in the history, what to leave out, and to ask when in doubt. The session-start banner and the second Hard Constraint say it too, but only Claude Code shows the banner by itself, and the constraint comes far down a long file.

- **The notice applies only where `TEMPLATE.md` exists,** as the Hard Constraints do. Copies receive the same files, and a copy may be private.
- **It names session-log turns, TODO items and what came up in the conversation,** because a session writes the first two itself, from the third.
- **The rule to push nearly every change defers to it,** in `AGENTS.md` and in `ROUTING.md`'s Standing Rules.
- The notice replaces `CLAUDE.md`'s own paragraph on the template rule, which it covers. `AGENTS.md` keeps that rule among its standing rules, and no Hard Constraint changed.

**On GitHub:** the repository's page has the description and the six topics the owner approved.

STATUS: CHECKPOINT
Completed: The notice, the description and the topics.
Next: Nothing scheduled. What is left under "Going public" in `TODO.md` waits for its date, or for contributions to open.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 84 | 2026-12-25

"Log and push everything so I can archive this session"

STATUS: CHECKPOINT

---

## [Claude] — Turn 85 | 2026-12-25

**Session close, so this session can be archived** (`turn-protocol.md` §6). The request is quoted in Turn 84.

**What the repository now holds from this session.**
- The local term check over the full history, clean, and the tests of the check itself (Turn 76).
- The template's new GitHub repository, at the same address and with the same history (Turn 78).
- The switch to public, and GitHub's settings (Turn 80). They were read back again at this close and are all in place, and every workflow run since the switch has passed.
- The notice that the repository is public, at the top of every file an AI tool reads first, and the page's description and topics (Turn 83).
- `TODO.md`: what is left under "Going public", and two new findings, one from Turn 76 and the one below.

**A correction to Turn 83.** It says Claude Code shows the session-start banner by itself. That holds only where PowerShell 7 is installed: the last step of `.claude/hooks/session-start.sh` looks for `pwsh` alone, and without it skips the sync check, banner included, and says nothing. Where only Windows PowerShell 5.1 is installed, a session has to run `scripts/sync-check.ps1` itself, as `ROUTING.md` Step 1 asks. The notice does not depend on the banner. The fix is described in `TODO.md`, under Known issues, and has not been made.

**What lived only in the conversation.**
- **How GitHub's settings were made:** with the GitHub CLI, signed in as the owner, not in the web interface. The menu names in `TODO.md` come from GitHub's documentation and were not checked on screen.
- **The full-history check can be split** to finish sooner: several PowerShell processes each take a share of the commits with `-Commits`. The last check before the switch ran that way.
- **What the owner approved first:** the new repository, each of GitHub's settings, the switch, and the description and topics. The text of Turn 83's notice was shown after it was pushed, because the owner had asked for that change directly. No change to it has been asked for.
- **One failed workflow run was removed before the switch,** and the owner told afterwards. Turn 78's push had started it while the repository was still private, so it never ran and held no log.

**Process notes.** The session worked on `main` throughout, under `.branch-authorization`. Its commits carry the owner's GitHub username and noreply address, and passed the hooks with the term list loaded.

**Open, and where it is tracked:** all in `TODO.md`. Under "Going public": the interaction limit's renewal by 2027-06-25, and what opening contributions needs. Under Privacy check upkeep: file names, beside the earlier items. Under Known issues: the session-start hook. Under Setup descriptions: the first real use of `first-run.md`.

No resume file: this turn and `TODO.md` hold what the next session needs.

STATUS: CHECKPOINT
Completed: The session's context recorded for archiving.
Next: The owner's choice from `TODO.md`. The session-start hook is a small fix that every session on such a machine would notice.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [HUMAN] — Turn 86 | 2026-12-25

Approved adding six suggestions from a fork to this repository's `TODO.md`.

STATUS: CHECKPOINT

---

## [Claude] — Turn 87 | 2026-12-25

**Six suggestions relayed from a fork are in `TODO.md`, each worded as a general case. None is started.** The fork found them when it compared itself with this template, and has tried the first three in its own copy of the checker.

- **Under *Checker noise*, four about `scripts/validate.ps1`:** findings in committed turns that nobody may correct are listed on every run; the passed-deadline check looks at the whole line instead of the words before the date; a stored source note is asked for a Version History; and every copy's run is headed with this template's name.
- **Under *Rules and claims*:** `STATUS: RETURN TO PHASE [N]` is used in three places but missing from both lists of signals.
- **Under *Decisions waiting on the owner*:** whether the template offers a home for code that several projects share.

**Checked before writing:** each still holds in the files as they are now, and none was on the list already. The deadline item also settles the existing one about dates in file names, and says so.

STATUS: CHECKPOINT
Completed: The six suggestions, on the list.
Next: Nothing scheduled.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 88 | 2026-12-25

Approved changing the GitHub Action so that its two self-tests run only when the scripts they test change.

STATUS: CHECKPOINT

---

## [Claude] — Turn 89 | 2026-12-25

**The GitHub Action runs its two self-tests only when what they test has changed.** Raised from a fork: in a private repository every started minute counts against the account's quota, and the self-tests are nearly all of a run.

- **Why:** of the 53 to 61 seconds a run takes here, the check itself is one. The self-tests take 41 to 50, and they test the scripts, not the push. GitHub rounds each job up to a whole minute. In the fork a run takes 66 to 87 seconds, so two minutes for every push; without the self-tests it is one.
- **What changed:** `.github/workflows/privacy-check.yml` compares a push or pull request with the version before it, for `scripts/`, `.githooks/`, `.gitattributes` and the file itself. If none of them changed, both self-tests are skipped. If there is nothing to compare with, as for a new branch or tag or a rewritten history, they run. The checks of commits, names and pull request text run every time, as before. A comment in `scripts/commit-sync-test.ps1` now says when it runs.
- **What it gives up:** a failing self-test shows on the push that caused it, and no longer on every push after it. A change in GitHub's own image that breaks a script shows only when the scripts next change; the image is pinned, which makes that unlikely.

**Tested** with the step's text as it stands in the file, in throwaway repositories: 18 kinds of push and pull request, among them a script changed in an earlier commit of the same push, a script deleted, renamed or only made executable, an empty commit, a new branch and a rewritten one. Both self-tests pass (16 of 16, 82 of 82).

STATUS: CHECKPOINT
Completed: The change, tested outside GitHub.
Next: Check on GitHub that this push runs the self-tests, and that the next one, which changes no script, skips them.
Waiting for: Nothing.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 90 | 2026-12-25

**On GitHub the change works as tested.** Turn 89's push changed the scripts, so its run went through both self-tests, and passed (54 seconds). This turn's push changes only this log, so its run is the other case: it should skip both and still check the commits. If it did not, the step *Did anything the self-tests cover change?* in that run's log is where to look.

STATUS: CHECKPOINT
Completed: The Action's self-tests tied to the scripts they test.
Next: Nothing scheduled.
Waiting for: Nothing.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [Claude] — Turn 91 | 2026-12-25

**The other case works on GitHub too.** Turn 90's push changed only this log. Its run skipped both self-tests, still checked the commits, passed, and took 11 seconds instead of 54.

**How the new step was tested, for whoever changes it next:** its text was taken out of the workflow file and run in throwaway repositories, with the earlier commit set by hand as GitHub would hand it over. Neither self-test covers that step.

**Closing the work of Turns 86 to 91:** the six relayed suggestions are in `TODO.md`, none started, and the Action's change is complete. Nothing else is open from it.

STATUS: CHECKPOINT
Completed: The Action's change, seen working both ways.
Next: Nothing scheduled.
Waiting for: Nothing.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 92 | 2026-12-26

Asked whether retrieval (RAG) could complement routing, as a fallback for what nobody routed or summarised, together with a storage level for messier sources. Approved adding three parts to the plan in `TODO.md` and pushing them.

STATUS: CHECKPOINT

---

## [Claude] — Turn 93 | 2026-12-26

**The retrieval plan in `TODO.md` has three new parts, under "Archive and fallback". None is started.**

- **An archive level** below `sources/` and `library/`, for messy material: easy to enter, no authority. Where it lives and how sensitive material is kept out are left open.
- **Rules for when to search:** routing first, then search when it falls short, before saying nothing is known, when the answer has real consequences, or when asked.
- **Finds become curated knowledge** through the existing flag and human approval, so routing answers next time.

**Why the search rules go beyond a fallback:** a session cannot tell an incomplete summary from a complete one, so a search that waits for routing to fail misses the gaps that matter most.

The plan's existing principles, phases and open questions are unchanged. The session was launched on a branch assigned by its environment; the work was done on `main`, under `.branch-authorization`.

STATUS: CHECKPOINT
Completed: The three parts, on the list.
Next: Nothing scheduled.
Waiting for: The owner.
Push status: Pending — pushing to `main` immediately after this turn.

---

## [HUMAN] — Turn 94 | 2026-12-26

"Please make sure all context from this session is logged and pushed to main. I want to be able to archive this session without losing any context."

STATUS: CHECKPOINT

---

## [Claude] — Turn 95 | 2026-12-26

**Session close, so this session can be archived** (`turn-protocol.md` §6). The request is quoted in Turn 94.

**What the repository now holds from this session.** Three new parts of the retrieval plan in `TODO.md`, under "Archive and fallback" (Turn 93). Nothing was built, and no other file changed besides this log.

**What lived only in the conversation.**

- **The owner's starting point.** The first question was what RAG is and whether to implement it here. The owner then made clear that they meant a tool ctxarx could use beside the library, or beside another storage level for messier and more complex sources, and not a replacement for routing. Their concern was that "augmented" goes against clear routing with valid and reliable answers, as opposed to guessing at what a pile of sources could say.
- **The answer to that concern,** which the new parts rest on: finding passages is not guessing, since it returns real text with a location. The risk comes when a model blends fragments into an answer. So search is used to locate, and the blending is ruled out.
- **The assessment for the template itself: not now.** Its Markdown came to about 525 KB (81,000 words), very roughly 130,000 tokens by a rule of thumb of four characters to a token, which many models can read at once. It has only a placeholder domain and no stored sources, so there is nothing to test search on, and the plan needs Python. Retrieval pays off in a copy with many long PDFs, sources in several languages, or answers missed because the wording differs.
- **How the advice changed.** The first answer suggested lowering the item's priority if no copy holds much source material. The archive idea is a good reason to have retrieval, because nobody curates a messy pile up front. The priority in `TODO.md` was left as it was.

**Suggested in the conversation, not decided, and not in the plan:**

- **Collect the test questions first:** 20 to 30 real ones from a copy in real use, each with the section that should answer it, before any search is built. The plan asks for them only before Phase 3. Without them, nobody can tell whether Phase 1 or 2 helped.
- **Try the cheap step before an index:** extract the text of stored PDFs and let sessions search it by keyword. AI coding tools can already search the Markdown that way, so a keyword index over Markdown alone may add little. It needs a small change to `ROUTING.md` Step 4, which keeps sources closed unless a task names the file.
- **Try it in one private copy with real documents,** starting with keyword search, and add search by meaning only if too much is still missed. This bears on the plan's open question about where to build first, and does not settle it.

**Asked and not answered:** whether any of the owner's copies already holds many PDFs or long sources, or has had sessions that failed to find something known to be there. The answer decides where a trial would make sense.

**Process notes.**

- The session's environment assigned it a branch. Nothing was committed there, and all work was done on `main`, under `.branch-authorization`.
- Commits carry the owner's GitHub username and noreply address, supplied by the environment. The harness's own default identity was not used.
- Turn 93's push passed the GitHub Action.
- `scripts/validate.ps1` passes with one warning, about a passed deadline in `TODO.md`. It is a false one: the date says when a finding was made. The fault is already listed there, under the passed-deadline check.

**Open, and where it is tracked:** in `TODO.md`, under "Retrieval (RAG) beneath routing". That includes the two archive questions, where it lives and how sensitive material is kept out. The three suggestions and the unanswered question above are recorded only in this turn.

No resume file: this turn and `TODO.md` hold what the next session needs.

STATUS: CHECKPOINT
Completed: The session's context recorded for archiving.
Next: The owner's choice. For retrieval, start with the unanswered question and the three suggestions above.
Waiting for: The owner.
Push status: Pushed with this turn, to `main`.

---

## [HUMAN] — Turn 96 | 2026-12-29

The owner asked that the template and its forks recognise competency repositories, make room for them and help to maintain them, and approved the wording.

---

## [Claude] — Turn 97 | 2026-12-29

**The template now knows competencies:** small repositories of know-how for one field, named `cmparx-<field>`, which the sessions of any fork use and add to.

- `ROUTING.md` (1.12 → 1.13): a general row in Step 2, which holds for every competency there is or will be; a sentence that sends a session back to the table when the work turns to something new; an entry in the Quick Task Guide on where a lesson goes that would help any project; and in the setup note, a nudge to fit the row to one's own work.
- `knowledge/flow/repo-mixing.md` (1.1 → 1.2): §15 says how a competency differs from a guest and from paired work.
- `Architecture.md` (1.10 → 1.11): the file list says so too.

STATUS: CHECKPOINT
Completed: Competencies recognised, used and added to.
Next: The forks take it over.
Waiting for: Nothing.
Push status: Pushed with this turn, to `main`.
