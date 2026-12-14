# Relayed Findings 2026-12-14

Version 1.4 | 2026-12-14 | Draft

---

## Document Purpose

Eleven findings relayed from one fork on 2026-12-14 for the owner's judgement, recorded as received and written as general cases. None is adopted; each is an open item in `projects/system/TODO.md`, Relayed findings awaiting judgement.

> **Not a rule.** Nothing here applies to any session. An item changes this repository only once the owner decides it and it is applied under this repository's system-layer discipline. Record the decision on the item in `TODO.md`, and update this document's Status column when one is settled.

---

## Index

- [How to Read These](#how-to-read-these)
- [§1 A factual "what did we decide?" question is not served by the routing path](#1-a-factual-what-did-we-decide-question-is-not-served-by-the-routing-path)
- [§2 Routing rows go stale when a project's scope moves, and nothing notices](#2-routing-rows-go-stale-when-a-projects-scope-moves-and-nothing-notices)
- [§3 Three validator checks that would have caught a large share of a fork's health-check findings](#3-three-validator-checks-that-would-have-caught-a-large-share-of-a-forks-health-check-findings)
- [§4 `ROUTING.md` discourages writing `session-log.md` while requiring a resuming session to read it](#4-routingmd-discourages-writing-session-logmd-while-requiring-a-resuming-session-to-read-it)
- [§5 No convention keeps a project `TODO.md`'s `Done` section from growing into a narrative](#5-no-convention-keeps-a-project-todomds-done-section-from-growing-into-a-narrative)
- [§6 An open question in a project's `TODO.md` can be silently narrowed into a settled premise](#6-an-open-question-in-a-projects-todomd-can-be-silently-narrowed-into-a-settled-premise)
- [§7 Executive Summaries and status tables fall behind their own sections](#7-executive-summaries-and-status-tables-fall-behind-their-own-sections)
- [§8 Nothing notices a session branch whose work never reached the default branch](#8-nothing-notices-a-session-branch-whose-work-never-reached-the-default-branch)
- [§9 A knowledge-update flag can wait for weeks with nothing surfacing it](#9-a-knowledge-update-flag-can-wait-for-weeks-with-nothing-surfacing-it)
- [§10 The pure-ASCII script check does not cover scripts written into project folders](#10-the-pure-ascii-script-check-does-not-cover-scripts-written-into-project-folders)
- [§11 A reused turn number that is already pushed stays an error forever](#11-a-reused-turn-number-that-is-already-pushed-stays-an-error-forever)
- [Version History](#version-history)

---

## How to Read These

The fork checked each finding on 2026-12-14 against this repository's `main` at commit `89ba172` (2026-11-02), by comparing contents. Each is a property of the template's own routing, conventions or checks, not of the fork's content, and the evidence is generalised. Keep it that way.

Each item is a proposal. Verify it against the current files before building anything, since this repository may have moved on. Where an item offers a choice, it is the owner's. Where the fork adopted something, its wording is a worked example, not a requirement. Validator changes go into `scripts/validate.ps1`, kept pure ASCII and checked to parse under Windows PowerShell 5.1. The items are independent unless one says otherwise.

**Already resolved here, so not relayed:** a history rewrite breaking forks' sync markers (now a content baseline, `upstream-sync.md` §2 and §7), and AI attribution in commit metadata (`scripts/commit-metadata-check.ps1`).

| § | Finding | Kind | Status |
|---|---|---|---|
| 1 | A factual "what did we decide?" question is not served by the routing path | Routing and conventions | Parts (1), (2), (4) adopted 2026-12-14: `ROUTING.md` Steps 2–3, `operating-principles.md` §2; (3), (5), (6) deferred |
| 2 | Routing rows go stale when a project's scope moves, and nothing notices | Standing Rule; optional check | Adopted 2026-12-14: `ROUTING.md` Standing Rules; the date marker not adopted |
| 3 | Three validator checks that would have caught a large share of a fork's health-check findings | Validator | Adopted 2026-12-14: `scripts/validate.ps1`, `MarkdownConventions.md` §7 and §10 |
| 4 | `ROUTING.md` discourages writing `session-log.md` while requiring a resuming session to read it | `ROUTING.md` wording | Adopted 2026-12-14: `ROUTING.md` Route, `turn-protocol.md` §4 |
| 5 | No convention keeps a project `TODO.md`'s `Done` section from growing into a narrative | Convention | Adopted 2026-12-14: `MarkdownConventions.md` §10, `projects/_template/TODO.md` |
| 6 | An open question in a project's `TODO.md` can be silently narrowed into a settled premise | Convention and turn protocol | Adopted 2026-12-14: `MarkdownConventions.md` §10, `turn-protocol.md` §4 |
| 7 | Executive Summaries and status tables fall behind their own sections | Authoring guideline | Adopted 2026-12-14: `authoring-guidelines.md` §3 |
| 8 | Nothing notices a session branch whose work never reached the default branch | Health check | Adopted 2026-12-14: `health-check.md` §3 |
| 9 | A knowledge-update flag can wait for weeks with nothing surfacing it | Validator | Adopted 2026-12-14: `scripts/validate.ps1`, `operating-principles.md` §5 |
| 10 | The pure-ASCII script check does not cover scripts written into project folders | Validator scope | Adopted 2026-12-14: `scripts/validate.ps1`, `Architecture.md` §6 |
| 11 | A reused turn number that is already pushed stays an error forever | Turn protocol and validator | Adopted 2026-12-14: `scripts/validate.ps1`, `turn-protocol.md` §1 |

---

## 1. A factual "what did we decide?" question is not served by the routing path

A user asked a plain factual question: which model had been chosen for a planned device. They had failed to find it by browsing, because nearly every file called the device by a nickname. A session traced the question through `ROUTING.md` step by step. **It found the correct answer, but only by reading beyond what the route specified, and only after confirming the answer was still current by a procedure the template does not describe.** Six findings follow, each about the routing shape rather than the fork's content. The evidence is one traced question, so treat them as hypotheses worth testing.

1. **Step 2 has no convention for which project files a row loads, and the usual choice misses decision questions.** The matched row loaded the project's `session-log.md` (last 3 turns) but not its `TODO.md`. The answer lived only in `TODO.md`'s settled section. In the fork, 14 of 21 project rows loaded the log tail without `TODO.md`. Nothing in `ROUTING.md`, `Architecture.md` or `MarkdownConventions.md` says which a row should name. *Proposed:* a convention that every project row loads the project's `TODO.md`, its current state.
2. **"Last 3 turns" selects by position, not relevance.** That tail is the right read for *"pick up where we left off"* and the wrong one for *"what did we decide?"*. A settled decision, being settled, is rarely in the tail. *Proposed:* Step 3's Q&A row says that a factual question about a project's current state reads its `TODO.md` settled sections first. The session-log tail is for resuming work.
3. **No register maps nicknames to the full identifiers of current picks.** *Proposed:* a project's `TODO.md` opens its settled section with a short **current picks** table: nickname, full identifier, decision date, pointer to the reasoning. It lives in `TODO.md`, so the edit that changes a decision also changes the table.
4. **No stated procedure confirms that a fact found is still current.** The session improvised four checks:
   - (i) the containing file declares itself the superseding record;
   - (ii) the statement is marked decided, not candidate;
   - (iii) no newer session-log turn reopens it, and `git log` shows no later commit touching it;
   - (iv) independent mentions agree.

   *Proposed:* a short "before answering a factual question" rule in `turn-protocol.md` or `operating-principles.md` naming these checks. If one fails, read the session log backwards from the reopening turn.
5. **Routing rows restate facts, not only scopes.** The matched row named the exact model. That helped once, but a fact in a row is a second copy that goes stale, and is then read as the answer before the real source is opened. *Proposed:* rows describe scope and trigger vocabulary and name a decided item only generically. The identifier lives in the current-picks table from (3). Consider this with §2.
6. **Load cost before a one-line answer.** Everything in Step 1 and the rest of `ROUTING.md` loads before Step 3 can classify a request as simple Q&A. At `89ba172` that is `ROUTING.md` at about 43 KB plus `operating-principles.md` at about 10 KB. *Tentative:* let a Q&A request skip the Hard Constraints, Standing Rules and Quick Task Guide, which govern changes rather than reads, or move them into a file loaded once a request will change something. Measure first.

**What to do:** decide (1) and (2) together, as one change seen from two sides; (3) and (5) together, since (5) depends on (3); (4) on its own; (6) only after measuring.

---

## 2. Routing rows go stale when a project's scope moves, and nothing notices

**The failure.** A project's scope changes: a purchase, a withdrawal, a move from planning into execution, a retirement. Its Step 2 row and `README.md` row stay as they were. **The row is not obviously wrong. It is accurate about a plan the project has abandoned**, which reads well on its own terms while routing a legitimate request elsewhere or nowhere. The validator checks that a retired project has no row; nothing checks that a live row still describes its project.

**Evidence from one fork.** Three instances in two days, all found by the human, none by a tool:
- Two rows were scoped to the purchasing stage of work already in execution. One read "(not yet purchased)" and so disqualified a real request, which fell to a domain-only row and never opened the project.
- A request naming both a device and a subject matched two rows, one of which loads no project.
- A row described a build path the project had withdrawn three weeks earlier. The obvious opening sentence for the real work would plausibly have reached the New Project catch-all and **opened a duplicate beside a long history.**

**What the fork adopted, offered as a worked example.** A Standing Rule in `ROUTING.md`: when a project's scope materially changes, the same turn re-reads that project's Step 2 and `README.md` rows and asks whether they still match. The rule names the one detection technique with a track record: **write the sentence a future session would plausibly open with, and trace it against the live Step 2 table.** All the instances above were found that way. The fork has applied it in-turn since 2026-09-17, and it has since caught further stale rows at the moment of change rather than weeks later.

**Optional, and the fork has not adopted it:** a mechanical floor. Each project carries a `routing-reviewed: YYYY-MM-DD` marker, and the validator warns when the project's `TODO.md` or `session-log.md` changed after it. "Checked, still correct" costs one dated line. *Caveats:* it is a proxy, since project files change often without the scope moving, so it may be noisy. A marker can also rot like any undated tag.

**Declined in the fork:** warning on stage words ("someday", "not yet", "planned") in a row. Those words are correct on genuinely someday-tier projects, so that check fires on accurate rows.

**What to do:** decide whether the trigger-plus-technique rule belongs in this repository's `ROUTING.md` Standing Rules, and decide separately on the marker.

---

## 3. Three validator checks that would have caught a large share of a fork's health-check findings

A one-time structural health check in a fork produced 42 findings. Four missing checks accounted for most of the confirmed drift. One of the four, the Version-History presence check, already exists here. The other three are below. The fork implemented them as warnings and has run them since 2026-09-10. **This is the observed-failure evidence this repository's `TODO.md` asks for when ranking enforcement gaps:** each check below answers a rule that was broken repeatedly in real use.

1. **An Active project has both a Step 2 row and a `README.md` Projects row.** Only the retired direction is checked today. Opening a project is a manual multi-step process, and the last two steps have no backstop; the fork lost a routing row three times and a README row once. **Gotcha:** compare with every non-alphanumeric character stripped from both sides. A row reading "Garden Project Phase 2" naively normalises to `garden-project-phase-2`, one hyphen off a folder named `garden-project-phase2`.
2. **Checkbox state agrees with its section:** no `- [x]` under `## Open`, no `- [ ]` under `## Done`. Refinements learned from running it:
   - **Check top-level items only** (`^- \[x\]`, no indent). A completed sub-step under an open parent is a legitimate progress marker, and warning on it makes the check noisy in exactly the projects that follow the template most closely.
   - **Decide what happens under headings other than `Open` and `Done`.** A project `TODO.md` with its own top-level headings escapes the check silently. Either treat every non-`Done` section as open, or print a notice that a file has unchecked sections.
   - **Items written as headings escape it entirely.** In the fork, two applied proposals filed as `### ✅ APPLIED …` sat under `## Open` for weeks. Consider stating that open items are checkboxes.
   - Cite the rule from a convention that states it. This pairs with §5.
3. **A `§N` reference resolves to a real section in the file it names.** In the fork this was the highest-yield check: six of the 42 findings were broken section references, while every markdown link resolved. Notes that matter:
   - strip code fences and everything from the Version History heading onward;
   - resolve the target by the last filename or domain name in the preceding ~140 characters of the line, falling back to the current file (and to the sibling `knowledge.md` from a `description.md`);
   - **skip a decimal reference when the target file has no subsection headings at all**: that shape cites an outside document, not a broken pointer.

**What to do:** implement in `scripts/validate.ps1`. Write the section sign as the escape `§`, since the script must stay pure ASCII. For each check, verify it fires on a planted violation and stays silent on a clean tree. Update `knowledge/flow/convention-enforcement.md` to match.

---

## 4. `ROUTING.md` discourages writing `session-log.md` while requiring a resuming session to read it

**Checked on 2026-12-14 at `89ba172`: still present.** The Route section says *"Do not emit STATUS signals or append to `session-log.md` unless explicitly asked."* Step 3 then requires a resuming session to open `session-log.md` and read the last 3 turns. **The write path is discouraged and the read path is mandatory**, so the resume path degrades silently as the log falls behind. `operating-principles.md` §1 also calls the session log the authoritative record of everything done, decided and approved. That contradicts the Route line.

**Evidence from one fork.**
- A full working day of substantive work produced no session-log entry: a long-open risk closed, a purchase, a settled build order. The facts went to `TODO.md` and a context file, so nothing was lost but the chronological spine.
- The same day, a session told the human a hardware fault was unexplained when its resolution was already in `TODO.md`. No chronological record reconciled the two files.
- **A second instance is the more telling one.** A deliberate end-of-session catch-up turn was written. Twenty-two minutes later, work it listed under `Next:` as outstanding was recorded as done in `TODO.md`. A session resuming the next day by Step 3 received a stale instruction to redo it. **Writing the log conscientiously does not fix this**, because the write happens at a point the session believes is the end. **The `Next:` line is where staleness turns into wrong action**, since it is read as a live instruction rather than history.

**Proposed, deliberately not "always log":**
- The anti-bloat intent is sound, since mature session logs are large. Replace the blanket prohibition with a **trigger list**: append when a risk opens or closes, a commitment is made, a decision is settled, a correction is issued, or a work item completes. Stay silent on Q&A, exploration, and turns that change nothing.
- Optionally, add a session-end disclosure that mirrors the "never leave a push silently pending" rule.
- Then make the read path and the written record converge: either the resume read also covers `TODO.md` (see §1), or forward-looking `Next:` lines are treated as superseded by any later `TODO.md` change.

**What to do:** decide the wording with the repository owner, and apply it to `ROUTING.md` (and `turn-protocol.md` if `Next:` handling changes).

---

## 5. No convention keeps a project `TODO.md`'s `Done` section from growing into a narrative

The template's project `TODO.md` has `Open` and `Done` sections, and nothing discourages a `Done` entry from growing into paragraphs. `operating-principles.md` names `session-log.md`, not `TODO.md`, as the authoritative record of what was done. A narrative `Done` section is duplicate weight every time the file is read, and it only grows. In one fork, one `TODO.md` carried over 600 words of `Done` narrative, much of it next to a "full trail: session-log Turn N" pointer that made it redundant.

**What the fork adopted, as a worked example:** a `MarkdownConventions.md` section on project `TODO.md` discipline. A `Done` entry is one line: what was done, the date, and a session-log turn pointer, not a restated narrative. It applies going forward, and existing entries are compacted opportunistically. The fork also added a one-line reminder to its project template's `## Done` section.

**On the justification, so it can be checked:** `TODO.md` is read whenever someone opens a project deliberately, and loaded by routing wherever a Step 2 row names it. §1 proposes that every row should. Do not claim it loads on every route unless that is true here.

**What to do:** add the convention to `MarkdownConventions.md` and the reminder to `projects/_template/TODO.md`, with version rows. No retroactive rewrite is implied.

---

## 6. An open question in a project's `TODO.md` can be silently narrowed into a settled premise

A project's `TODO.md` is the only file in this architecture that holds the project's open questions, is rewritten in place, and carries no change record. `MarkdownConventions.md` §2 exempts it from Version History, for sound reasons that do not protect it here. A session can turn "decide **whether** X is wanted" into "decide **which** X", then build on the narrower version for many turns. Nothing shows it happened.

**Evidence from one fork, both instances caught by the human:**
- A hard requirement was derived from a goal the project never held; the assumption came from the product category's marketing.
- "Decide **whether** an expansion board is wanted" was rewritten as "decide **which** machine gets it". **The session narrated the change in the same turn** ("a materially different question") and made it anyway. The narrower premise rode in the `Next:` line of four consecutive turns before the human asked when that had been agreed.

**What the fork adopted, as a worked example:**
- (a) In `MarkdownConventions.md`, **an open item's question form is load-bearing.** A session may freely add price, detail, links or findings. It may not narrow the question ("whether" to "which", "if" to "when", dropping an option, restating a choice as a decision) without the human's confirmation.
- (b) In `turn-protocol.md` §4, a turn that narrows an open item surfaces it in its CHECKPOINT and waits. The heuristic that makes this nearly free: **if you are writing a sentence explaining why the question has changed shape, that sentence is the signal — stop and ask.**

**Declined in the fork:** a pre-commit check that required the session log to be staged whenever an open bullet was edited in place. It cannot tell narrowing from the detail-adding that (a) permits, so it would fire mostly on legitimate edits and teach people to bypass the hook. **The gap was a missing gate at the moment of narrowing, not missing records:** the session log had recorded both instances accurately.

**What to do:** decide on (a) and (b).

---

## 7. Executive Summaries and status tables fall behind their own sections

**The failure.** A domain's body section is updated correctly when something changes: built, bought, done, live, retired. The Executive Summary bullet or status-table row that restates the same fact is not. `authoring-guidelines.md` §8 and `health-check.md` catch this periodically. **Nothing ties the check to the edit that causes the drift.** `authoring-guidelines.md` §4 Correction discipline comes closest: after an approved correction it checks copies of the fact in other files, but not the same file's own summary.

**Evidence from one fork, one maintenance pass.** Four of seven domains had a summary or status line contradicting its own body:
- A cabling job recorded as done in the body for six weeks, while the summary and the status table still said "not yet executed".
- A build's remaining-steps list naming three steps completed one to four weeks earlier.
- A service summary saying "the only service running" after a second had been running for days.
- A server summary saying a service was "migrating in" seven weeks after the migration finished.

The summary is what a session loads when it loads only one section, so these were the versions sessions most often read.

**Proposed:** a per-edit rule in `authoring-guidelines.md`, beside the Executive Summary rules (§3) or extending §4's Correction discipline. When an edit changes the status of something, search the same file's Executive Summary and any status table for the same subject and update them in the same edit. **A mechanical check is not proposed:** matching status words across sections would be noisy.

**What to do:** decide the wording and placement.

---

## 8. Nothing notices a session branch whose work never reached the default branch

**Evidence from one fork.** A session's branch held three commits: several session-log turns and one knowledge-layer edit. They never reached the default branch, and the branch sat unnoticed for seven weeks. Later sessions re-entered most of its facts by other routes, and gave their own turns the same numbers. One dated event and one troubleshooting account existed only on the branch. **It was found only because a maintenance pass listed the remote branches by hand.**

**What exists here now.** The Standing Rule "Never leave a branch silently unmerged" and the session-start sync check cover the branch a session is on. Auto-deleting head branches covers merged pull-request branches. **Nothing looks at a branch left behind by an earlier session**, which is where this one was.

**Proposed:** add a step to `health-check.md` (and any maintenance checklist): list the remote branches, compare each with the default branch, and report every branch with commits not on it. Optionally, `sync-check.ps1` could print the same at session start.

**Gotchas:**
- **Compare by patch content, not ancestry:** `git cherry <default> <branch>`. Work is often landed by rebase or cherry-pick, so ancestry reports merged work as unmerged.
- **Cloud sessions often clone shallow** (about 50 commits), and then `merge-base` and `cherry` fail or report everything as unmerged. Fetch full history first (`git fetch --unshallow`).
- Harness-assigned branch names are random, so judge by content, never by name.
- A session may be refused permission to delete a remote branch, so the check reports and the human deletes.

**What to do:** decide where the step lives.

---

## 9. A knowledge-update flag can wait for weeks with nothing surfacing it

**Evidence from one fork.** A `[FLAG FOR KNOWLEDGE UPDATE]` was raised in a project's `TODO.md`: a domain described a feature of a running service as active, when it had been off for three weeks. The finding was verified, then **waited four weeks without anyone seeing it.** For all that time the knowledge file stated the wrong thing to every session that loaded it. Knowledge flags sit wherever they were raised, and nothing gathers them. `turn-protocol.md`'s session close lists open flags for the session that raised them; nothing lists them for anyone later.

**Proposed:** `validate.ps1` lists every `[FLAG FOR KNOWLEDGE UPDATE]` block found in a project `TODO.md` outside its `Done` section, with the date it was raised, and warns past an age threshold (14 days, say). One line per flag tells the human what is waiting on them.

**Gotchas:**
- The flag format is usually written inside a code fence. The validator's code-fence stripping would hide every flag, so scan the raw text.
- Skip Version History rows and `Done` sections, where applied flags are recorded.

**What to do:** implement in `scripts/validate.ps1` (pure ASCII), and verify with a planted flag inside a fence.

---

## 10. The pure-ASCII script check does not cover scripts written into project folders

**Checked on 2026-12-14 at `89ba172`:** the check in `scripts/validate.ps1` scans `scripts/`, `.githooks/` and `.claude/hooks/`, a scope reviewed and kept on 2026-10-28. Forks also write PowerShell scripts for their own Windows machines into project folders (`projects/*/outputs/`): diagnostics, audits, acceptance tests. The human runs these on Windows, often under Windows PowerShell 5.1.

**Evidence from one fork.** Two such scripts failed to parse on their target machines for exactly the reason this check exists: an em dash decoding to a closing quote. Six of the fork's twelve project scripts carried non-ASCII characters. The fork now warns on any `.ps1` in the repository that would not parse that way, and all of them are now pure ASCII.

**Proposed:** extend the scan to every PowerShell file (`.ps1`, `.psm1`, `.psd1`) in the repository, excluding `.git/` and `temp/`. Outside the three folders it can be a **warning** rather than an error. The error's own reasoning ("the one check whose failure disables every other check") holds only for the repository's machinery, while a project script fails only on the machine it was written for. Shell scripts and other languages outside those folders can stay unscanned, since they are not parsed by PowerShell. **Use this repository's rule, not the fork's:** the fork exempts files that carry a BOM, but this repository's reasoning against BOMs (PowerShell 7 strips them invisibly on save) argues for checking every file the same way.

**What to do:** widen the scan, verify with a planted project script, and update `Architecture.md` §6 (Script portability) and `convention-enforcement.md` §5 to match.

---

## 11. A reused turn number that is already pushed stays an error forever

**What exists here.** `turn-protocol.md` §1 "If you miscount" makes a skipped number a warning and a reused or out-of-order number an error: fix it before committing, and if it is already committed, raise it with the human. **That is where the guidance stops.** If the human decides to leave the number as it is, which is the choice that keeps append-only intact, `validate.ps1` reports the same error on every run from then on. The validator's own comment states why that is harmful: a permanent error trains a reader to ignore errors, including the ones that matter.

**Evidence from one fork.** It happened twice in five weeks, both times because two sessions working in parallel each appended the next number to the same log. The first time, the human chose to have the checker taught to accept the break. The second time, the human chose to renumber the committed heading, a deliberate exception to append-only, because no other option made the error go away.

**What the fork adopted, as a worked example.** A later turn records the break with one line per breaking header, naming it exactly:

```
Numbering break acknowledged: [Role] — Turn 43 | 2026-11-05
```

The validator then accepts that break. It matches role, number and date, and only when the line comes after the header it names, and only outside a code fence, so an acknowledgment cannot be written in advance, point at the wrong turn, or be quoted by accident. Numbering continues from the last number used. The line is itself an append, so nothing committed is edited, and the record of the mistake stays in the log.

**Notes:**
- The em dash in the line must be matched as `—` in `validate.ps1`, as the turn-header pattern already is, to keep the script pure ASCII.
- **The acknowledgment is the human's decision, not a session's.** That matches §1's existing "raise it with the human"; the line records the decision rather than replacing it.
- Optional prevention: in at least the second collision, the turn was numbered before another session's turns had landed. `git-collaboration.md` could say to re-check the last turn number after the fetch that precedes a push.

**What to do:** decide with the owner whether a committed reuse may be acknowledged this way. If yes, update `turn-protocol.md` §1 and `validate.ps1`, and test with a planted reuse with and without the line.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-12-14 | Initial version: eleven findings relayed from a fork, filed for judgement. |
| 1.1 | 2026-12-14 | Status: §5–§8 adopted, §4 in progress. |
| 1.2 | 2026-12-14 | Status: §2 and §4 adopted. |
| 1.3 | 2026-12-14 | Status: §3 and §9–§11 adopted. |
| 1.4 | 2026-12-14 | Status: §1 in part, the rest deferred. Every finding is now decided. |
