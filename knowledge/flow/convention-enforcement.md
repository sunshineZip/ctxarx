# Convention Enforcement

Version 1.9 | 2026-12-22 | Production

---

## Document Purpose

Maps every convention this template states to whether anything actually enforces it. Answers "is this rule checked, or is it honour-system?" without reading a thousand lines of PowerShell, and gives a new rule somewhere to declare its enforcement status at the moment it is written.

> **Routing check:** This is a reference map, not a procedure. Reading it does not authorise you to act — complete `ROUTING.md`'s Route steps first.

> **Edit guard:** Changes to this file are system-layer work. Route to `projects/system/` and record the change in `session-log.md` before editing. Add a row here whenever a convention is added to `MarkdownConventions.md` or `knowledge/domains/authoring-guidelines.md`, or whenever a check is added to `scripts/validate.ps1`.

---

## Index

1. [How to Read This Map](#1-how-to-read-this-map)
2. [Markdown Conventions](#2-markdown-conventions)
3. [Domain Authoring Guidelines](#3-domain-authoring-guidelines)
4. [Flow Protocol Rules](#4-flow-protocol-rules)
5. [Checks Without a Stated Convention](#5-checks-without-a-stated-convention)
6. [Open Gaps, Ranked](#6-open-gaps-ranked)
7. [Version History](#version-history)

---

## 1. How to Read This Map

Three statuses, and the distinction between the last two is the whole point of this file:

| Status | Meaning |
|---|---|
| **Checked** | `scripts/validate.ps1` enforces it. The Check column names how, and whether a violation is an error or a warning. |
| **Judgement** | Cannot be mechanised, and saying so is a decision rather than an omission. These rely on the model and the human, and a Maintenance Pass (`knowledge/domains/authoring-guidelines.md` §8) is where they get reviewed. |
| **Gap** | Should be checked and is not. A real backlog item, not a design choice. §6 ranks them. |

**Why this file exists.** `scripts/validate.ps1` grew by accretion — several of its own comments say so, describing bug shapes that recurred independently in three places and checks that silently skipped a whole file. Nothing had ever audited the result for coverage, so conventions accumulated in `MarkdownConventions.md` and `authoring-guidelines.md` as though stating them were sufficient. Conventions with nothing behind them decay silently, the template's own files included.

An unenforced rule does not decay gracefully into a weaker rule. It decays to zero, and takes the credibility of neighbouring rules with it: a session that finds three conventions quietly violated stops treating the fourth as binding. The reverse error is just as real — a rule stated as absolute that reality has legitimate exceptions to, never discovered because nothing ever exercises it against real content.

**Not a substitute for running the validator.** A green run means the Checked rows passed. It says nothing about the Judgement or Gap rows, and this template's own history shows a clean run coexisting with real violations of its own conventions.

---

## 2. Markdown Conventions

Source: `MarkdownConventions.md`.

| Rule | Section | Status | Check or reason |
|---|---|---|---|
| Frontmatter present and correct on domain/project instance files | §1 | Checked | Type and folder-name checksum, both errors |
| Header Status field vocabulary | §1 | Checked | Warning. Two vocabularies: project TODO files use Active/Retired, everything else uses Draft/Review Pending/Production/Retired |
| Root, flow and registry files carry no frontmatter | §1 | Gap | Nothing checks it; a violation is caught only by hand |
| Frontmatter never carries a status or version field | §1 | Gap | Cheap to add alongside the existing frontmatter check |
| Title matches filename | §1 | Gap | Mechanical and unchecked |
| Date is ISO 8601 | §1 | Checked | Indirectly — the shared date pattern is required wherever a header line is parsed |
| Document Purpose is one to two sentences | §1 | Judgement | Sentence count is measurable; whether the scope is right is not |
| Retirement sets Status and adds the blockquote | §1 | Checked | Status consistency across description, knowledge and the index is checked; blockquote presence is not |
| Start all documents at 1.0 | §2 | Checked | Warning on a first Version History row below 1.0 |
| Version and date updated on every edit | §2 | Checked | Indirectly — header version must match the latest Version History row |
| Version History rows are append-only | §2 | Checked | Error, compared against the last commit. Rows relocated to a paired `<basename>-history.md` are accepted, but only when archive and live table together still reconstruct what was committed — relocation passes, deletion and edits to archived rows do not |
| Version History required | §2 | Checked | Warning, scoped to root, knowledge and library documents |
| Version History kept small in the files nearly every session loads | §2 | Checked | Warning on four named files over 6,000 characters, or over 25% and 2,000 characters; long rows counted only inside it |
| Version History rows under 300 characters | §2 | Checked | Only inside the size warning above, by design |
| Version History is always the last section | §2 | Gap | Position is not checked, only presence |
| Index required over four sections | §3 | Checked | Warning. Domain description files are §3's own exception |
| Heading levels never skip | §3 | Gap | Mechanical and unchecked |
| Sections named for content, not workflow phase | §3 | Judgement | Requires knowing what the section is about |
| Right content type for the content | §3 | Judgement | Table versus list versus prose is an editorial call |
| Backslash escapes only in the two named cases | §4 | Gap | Worth a check |
| No blank lines between list items | §4 | Gap | Mechanical and unchecked |
| No HTML entities | §4 | Gap | Mechanical and unchecked |
| Bold and italics used sparingly and for their stated purposes | §4 | Judgement | Editorial |
| No blank lines between table rows | §5 | Gap | Mechanical, and a real corruption risk, unlike most of this column |
| No empty table cells | §5 | Gap | Mechanical and unchecked |
| One topic per table, short headers | §5 | Judgement | Editorial |
| Fenced code blocks with language hints | §6 | Judgement | Whether a hint helps depends on the content |
| Section references resolve to a numbered section | §7 | Checked | Warning. The target is the file named in the 140 characters before the reference, else the file itself; table rows naming no file are skipped, as their numbers usually cite the document a heading above names |
| Internal links are relative, spaces encoded | §7 | Checked | Partially — links from domain files into sources and the reference index are resolved; other internal links are not |
| Validity and confidence signals used correctly | §8 | Judgement | Whether a claim is verified cannot be determined from the text |
| `[SENSITIVE]` content stays out of Executive Summaries and other always-loaded sections | §8 | Judgement | Not a gap. A scan for the tag in an Executive Summary cannot catch the typical case: a domain that classifies sensitivity per section in a local legend produces a copy in its Executive Summary that carries no tag at all. Catching it needs a reader who knows what the content is |
| Writing style rules | §9 | Judgement | Editorial |
| A project `Done` entry is one line with a turn pointer | §10 | Judgement | Length is measurable, but a long entry can be right; reviewed by hand |
| Ticked items move to `## Done`; nothing unticked sits there | §10 | Checked | Warning, top-level items only. Under `## Open` it flags a ticked item in no group and a `###` group whose items are all ticked |
| An open item's question is not narrowed without the human | §10 | Judgement | A check cannot tell narrowing from adding detail; a hook requiring the session log on every edit of an open item was considered and rejected for that reason |

---

## 3. Domain Authoring Guidelines

Source: `knowledge/domains/authoring-guidelines.md`.

| Rule | Section | Status | Check or reason |
|---|---|---|---|
| Domain knowledge file is named knowledge.md | §1 | Checked | Existence is checked per domain |
| Header block and frontmatter | §2 | Checked | Same checks as §2 above |
| Index present, entries resolve, sections not orphaned | §3 | Checked | Both directions. The four structural sections are exempt from the orphan direction only |
| Executive Summary present | §3 | Gap | Mandated in a fixed position and never checked for existence |
| Required sections appear in the stated order | §3 | Gap | Presence is checked for some; order is not checked at all |
| Index entries name key concepts, not just titles | §3 | Judgement | Whether a description is useful for routing is a judgement |
| Executive Summary and status tables kept in step with the body | §3 | Judgement | Matching status words across sections would be noisy |
| Every fact has one owning section | §4 | Judgement | Detecting a restated fact requires understanding it |
| Behavioural claims are hedged | §4 | Judgement | Distinguishing a hedged pattern claim from a bare trait claim is not mechanical |
| Cross-domain references are reciprocal | §5 | Checked | Warning, with scope-exclusion pointers worded differently from real drift |
| Signals applied per claim, not per section | §6 | Judgement | Same reason as §8 above |
| Version History row names the section changed | §7 | Judgement | Editorial |
| Maintenance Pass items | §8 | Judgement | A procedure, not a rule a file can violate |
| Domain size and Executive Summary heaviness | §8 | Checked | Three warning thresholds, deliberately lagging indicators rather than limits. Each warning states §8's actual test in its own text, because citing §8 while printing a fixed-sounding number was read as a threshold rule and nearly caused two wrong splits. The two split proxies are suppressed by a `Split assessed` declaration (§3), so a domain judged cohesive stops being re-flagged; the Executive Summary warning is not suppressible, since it measures a concrete load cost rather than offering a heuristic |
| Domain declarations are registered, not free-form | §3 | Checked | Partially — only `Split assessed` is machine-read, and only its format is validated. `Mixable into other forks` and `Sensitive throughout` are read by a session, so nothing checks them |
| Source manifest exists and rows resolve both ways | §9.1 | Checked | Errors for missing files, warnings for orphans |
| Every stored source is cited from the owning document | §9.1 | Gap | A stored source cited nowhere is invisible to every session |
| Document classification runs on every qualifying upload | §9.1 | Judgement | Documented explicitly as having no mechanical backstop — a skipped classification leaves no artifact for a hook to inspect |
| Reference works registered, stored ones resolve | §9.2 | Checked | Errors and orphan warnings, both directions |
| Cornerstone promotion is human-gated | §9.3 | Judgement | A Hard Constraint on behaviour, not a file property |
| Referential integrity across sources and library | §9.4 | Checked | This is the check §9.4 describes |

---

## 4. Flow Protocol Rules

Source: `knowledge/flow/turn-protocol.md` and `knowledge/flow/operating-principles.md`, plus three `ROUTING.md` Hard Constraints, the template rule and the two on git metadata, each mapped here when it was written. The rest of `ROUTING.md` has no section in this map yet (an open item in `projects/system/TODO.md`).

| Rule | Source | Status | Check or reason |
|---|---|---|---|
| While `TEMPLATE.md` exists, the repository holds nothing personal or fork-specific | ROUTING Hard Constraints | Checked | For listed terms only. `scripts/template-content-check.ps1` checks the lines each commit adds to files against the owner's term list: from the pre-commit hook, from `scripts/commit-push.ps1` after staging, from the pre-push hook for every commit not yet on a remote, and in the GitHub Action. Its `-All` mode scans every tracked file once. It does nothing in a fork. The rule's one exception, the owner's name as copyright holder, is exempt on exactly its lines: a line starting `Copyright (c) ` in `LICENSE`, and one starting `Copyright (c) ` or `ctxarx by ` in `README.md`; tested in `scripts/privacy-check-test.ps1`. Not shapes, since the template's documentation holds invented examples on purpose. The rule is also stated wherever a session starts (`scripts/sync-check.ps1`, `AGENTS.md`, `CLAUDE.md`). Anything not on the list, including a fork name nobody enrolled, stays a judgement |
| Git metadata names no AI tool and carries no personal identity | ROUTING Hard Constraints | Checked | Not by `validate.ps1`, which checks only that the files exist. `scripts/commit-metadata-check.ps1` runs from the commit-msg hook, from the pre-push hook for every commit not yet on a remote, and from `scripts/commit-push.ps1` whether or not hooks are active. Attribution and identity are errors with no override; a plain mention is an error that one command can override. GitHub's own identity is accepted as committer, never as author, on pushed commits only. The GitHub Action `.github/workflows/privacy-check.yml` runs it again on every push, including commits made in GitHub's web interface, and on pull request titles and descriptions, after the fact. File contents are not checked |
| Git metadata carries no personal or sensitive information | ROUTING Hard Constraints | Checked | Not by `validate.ps1`, which checks only that the files exist. `scripts/privacy-check.ps1` runs from the commit-msg hook, from the pre-push hook for every commit not yet on a remote and every branch and tag name, and from `scripts/commit-push.ps1` whether or not hooks are active. Shapes (email, phone and CPR numbers, IBAN) are always checked; the owner's hashed term list, from `git config privacy.listPath`, `PRIVACY_TERMS` or a committed `.privacy/denylist.csv`, only where the key is present, with a warning where it is not. Errors, no override. `scripts/privacy-check-test.ps1` tests it. The GitHub Action `.github/workflows/privacy-check.yml` runs it again on every push and on pull request titles and descriptions, after the fact, and fails without the key once the repository's list has entries. What counts as personal beyond the shapes and listed terms stays a judgement |
| Turn numbers are sequential, never reused | turn-protocol §1 | Checked | Two severities, because only one of the two failures is fixable. A reused or out-of-order number is an error — it makes later references ambiguous. A skipped number is a warning: append-only makes it uncorrectable once committed, and an error nobody can clear teaches a reader to ignore errors A break the human chooses to leave is accepted once a later turn acknowledges it by name. |
| Every non-HUMAN turn ends with a STATUS line | turn-protocol §1 | Checked | Error. HUMAN turns are exempt by design |
| STATUS signal is in the known vocabulary | turn-protocol §2 | Checked | Warning, since forks legitimately add project-type signals |
| BLOCKED carries Reason, Need and Suggested contact | turn-protocol §3 | Checked | Error |
| Session log is append-only | operating-principles §2 | Checked | Error, compared against the last commit |
| Narrowing an open item waits at the CHECKPOINT | turn-protocol §4 | Judgement | Same reason as the §10 row in §2 above |
| CHECKPOINT and PROJECT COMPLETE field formats | turn-protocol §4, §5 | Gap | The STATUS line is checked; its required sub-fields are not |
| Knowledge-layer edits go through a flag | operating-principles §5 | Checked | Indirectly, by the pre-commit hook requiring the session log in the same commit. Not on a clone without PowerShell that has opted into hook warnings (`Architecture.md` §6, Script portability): nothing re-runs this check after the push |
| A knowledge flag waiting for review is visible, with its age | operating-principles §5 | Checked | Lists each flag under `## Open` in a project `TODO.md` with its `Raised:` date; warning after 14 days. Scans raw text, since flags sit in code fences |
| Findings route to the right flag type | operating-principles §5 | Judgement | Classifying a finding is the judgement the flag exists for |

---

## 5. Checks Without a Stated Convention

These run but map to no rule in the convention documents. They are structural preconditions rather than authoring conventions, and are listed so the map is complete in both directions.

- Required root files, entry point, flow files and git hook scripts all exist.
- `core.hooksPath` is actually set to `.githooks` in this clone — warning, because a fresh clone does not inherit it and the hooks are inert until it is.
- No PowerShell or shell script under `scripts/`, `.githooks/` or `.claude/hooks/` contains a non-ASCII character — error. It scans `.ps1`, `.psm1`, `.psd1` and `.sh` files and files without an extension, as the hooks are; other kinds of script a fork keeps there, such as Python, are not parsed by PowerShell and are not scanned. Stated in `Architecture.md` §6 (Script portability) rather than in a convention document, because it is a property of executable files rather than of authored prose. A single em dash stops a `.ps1` parsing under Windows PowerShell 5.1, which takes the validator down with it: this is the one check whose failure disables every other check in this file, so it is an error rather than a warning. The rationale sits in full above the check itself in `scripts/validate.ps1`, on the assumption that whoever trips it will be reading the script, not this map.
- No PowerShell file elsewhere in the repository contains a non-ASCII character — warning. Stated in `Architecture.md` §6 (Script portability). A warning, not an error, because such a file breaks only itself.
- The three git hooks and `.claude/hooks/session-start.sh` are stored with the executable bit — error. Stated in `Architecture.md` §6 (Script portability). Without it, git on Linux and macOS skips the hook with only a hint, and the session-start hook cannot run, so the layers they carry go quiet with nothing visibly wrong. It reads the mode from git's index, which is the same on every platform.
- No file sits in `incoming/` other than its `.gitkeep` — warning. Stated in `Architecture.md` §2. It reads the folder itself, recursively, because the folder is git-ignored and git cannot see what is in it.
- No header line or Version History row carries a date in the future — warning. The first check in this repo that compares a date against *today* rather than against another date in the repo. Both are permanent append-only records, so a wrong date written into one cannot be corrected cleanly afterwards.
- No unchecked item in a project `TODO.md`, or in a domain's optional Open Items / Next Actions section, states a deadline that has already passed — warning. Deliberately narrow: most past dates in open items record when an item was *raised*, not a deadline, so an unscoped check is mostly noise. Requiring a deadline cue word and excluding dates that follow a recording verb leaves close to only the real ones. Its cue list is English and a fork working in another language will need to extend it.
- Every domain has a description and a knowledge file.
- The domain index's Last Updated column is not older than the domain's own files.
- A retired project no longer has a live routing row, and an Active one has one; where `README.md` has a table naming project folders, an Active project has a row there too. Project names are compared with everything but letters and digits removed.

---

## 6. Open Gaps, Ranked

Highest value first. Ranked by whether the rule is mechanically decidable, how badly a violation renders, and how likely a fork is to hit it in normal use.

1. **No blank lines between table rows, and no empty cells** (§5). Both mechanically decidable, and the first silently corrupts rendering rather than merely looking untidy.
2. **Executive Summary present** (authoring-guidelines §3). Mandated, always in the same place, trivially checkable, and currently invisible if missing.
3. **Every stored source is cited from its owning document** (§9.1). The reverse direction is already checked; a stored source cited nowhere is never found by routing.
4. **Root, flow and registry files carry no frontmatter, and frontmatter never carries status or version** (§1). Both extend the frontmatter check that already exists.
5. **Version History is the last section** (§2). Presence is checked; position is not.
6. **Backslash escapes outside the two named exceptions** (§4). Worth adding now that the rule is correct — a check written against the old wording would have flagged correct content.
7. **Heading levels never skip, no HTML entities, title matches filename** (§1, §3, §4). Mechanical, low individual value, cheap in aggregate.
8. **Aged `[TIME-SENSITIVE]` claims** (`MarkdownConventions.md` §8). The signal already means "re-verify before relying on this" and nothing records when it last was, so a warning on a file that has not been touched in N months is the obvious complement to the passed-date check in §5. Ranked last deliberately: this template contains no real `[TIME-SENSITIVE]` claim at all — only the instruction text describing the signal — so there is nothing here to calibrate N against, and a threshold picked without calibration is how a check becomes noise. Note for whoever builds it: a fork may write the signal as an emoji as well as text. Key on the text tag.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-27 | §5: the hooks' executable bit and files left in `incoming/` are checked. |
| 1.2 | 2026-10-27 | §2: the Version History size warning and the row-length guidance it carries. |
| 1.3 | 2026-10-28 | §5: the ASCII check scans PowerShell and shell scripts and the hooks only. |
| 1.4 | 2026-10-28 | §5: the ASCII check also scans `.claude/hooks/`. |
| 1.5 | 2026-12-14 | §4: the knowledge-layer row names the one setup where its hook does not run. |
| 1.6 | 2026-12-14 | §2, §3, §4: rows for the TODO discipline, the Executive Summary kept in step, and the narrowing gate, all judgement. |
| 1.7 | 2026-12-14 | Round 2 of the relayed findings: rows for section references, checkbox placement, waiting knowledge flags, active projects' routing rows, project-folder PowerShell files and acknowledged numbering breaks. |
| 1.8 | 2026-12-14 | §4: the template rule is stated in `AGENTS.md`, the entry point for every tool. |
| 1.9 | 2026-12-22 | §4: the template rule's one exception, the owner's credit lines, and the content check's matching exemption. |
