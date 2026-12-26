---
type: project
project: system
---

# System — TODO

Version 1.0 | 2026-10-20 | Active

> **Routing check:** This is a task tracking file, not a work queue. Do not start work on any item here unless you have completed ROUTING.md routing and received explicit human confirmation for this session.

> **Push policy:** Nearly every change made while working in this project must be committed and pushed (`.\scripts\commit-push.ps1`) — see `ROUTING.md` Standing Rules for cadence guidance. If a push is deferred until a work segment finishes, flag it explicitly to the human before the turn ends; the human may end the session at any point.

---

## Open

### Privacy check upkeep

- [ ] **A by-hand run with no term list configured passes silently,** exactly as a clean run does: `scripts/privacy-check.ps1` and `scripts/template-content-check.ps1` print nothing and exit 0 when no list is found (a list path naming a missing file does warn). Found on 2026-12-24 (Turn 74). A one-line summary of what was checked, such as the number of entries and commits, would tell the two apart. *Judgement:* the hooks run these on every commit, so the line must not become noise there.
- [ ] **The content check over the full history prints nothing while it works,** about half a minute under PowerShell 7 on Linux and longer under Windows PowerShell 5.1, which reads as a hang (Turn 74). A progress line every so many commits, or a note wherever a full-history run is suggested.
- [ ] **By-hand runs on Windows need the execution policy lifted for the process,** and some guides give bare `./scripts/...` commands, which Windows refuses by default (Turn 74). State one standard by-hand form in `knowledge/flow/privacy-setup.md`, for example `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force` first, in that window only. Say there too that `scripts/privacy-enrol.ps1 -Test` waits for typed input, so commands pasted after it are read as test lines.
- [ ] **File names are not checked:** `scripts/template-content-check.ps1` reads the lines a commit adds, so a listed term in a file or folder name passes unnoticed. Found in Turn 76, where every file name in the history was checked separately and found clean. Check added and renamed paths too, and report a hit by its label only, since the path would repeat the term.
- [ ] **Keep cloud environments' copies of the term list current without doing it by hand.** A cloud environment holds the list in `PRIVACY_TERMS` and the key in `PRIVACY_HMAC_KEY`, and both are updated by hand after every change (`knowledge/flow/privacy-setup.md` §6). That is too much upkeep to rely on; find a more dynamic way.

### Known issues

Each item below is enough to start from. They are system-layer work, logged in `session-log.md`; items marked *judgement* need the owner's decision first, and a change to `ROUTING.md` is shown to the owner before it is made.

**Commit and sync path** (`scripts/commit-sync-test.ps1` tests both scripts end to end):

- [ ] **The session-start hook skips the sync check, and its banner, where only Windows PowerShell 5.1 is installed.** The last step of `.claude/hooks/session-start.sh` looks for `pwsh` alone, and skips `scripts/sync-check.ps1` without a message when it is missing (Turn 85). Fall back to `powershell.exe -NoProfile -ExecutionPolicy Bypass -File`, as the git hooks do. Until then, a session on such a machine runs the check itself (`ROUTING.md` Step 1).
- [ ] **Run `scripts/commit-sync-test.ps1` under Windows PowerShell 5.1.** Its fixture and its handling of the hooks' executable bit changed on 2026-10-27 and were run only under PowerShell 7 on Linux. The part most likely to differ is a copy losing the executable bit where git records no file modes.
- [ ] **Append-only rules hold only when someone runs the validator by hand.** `scripts/validate.ps1` compares session logs and Version History tables with `HEAD`, so once a change is committed it passes. Either compare the staged content with `HEAD` in `scripts/pre-commit-check.ps1`, or run the whole validator there, and record the real enforcement point in `knowledge/flow/convention-enforcement.md`. *Judgement.*
- [x] **The sync's tracked paths missed newer template files.** `upstream-sync.md` §3, and its hand-kept mirror in `scripts/pre-commit-check.ps1`, lacked `knowledge/domains/_template/`, `projects/_template/`, `.gitattributes` and the `<basename>-history.md` archives (`.gitignore` was added on 2026-10-27). All added on 2026-10-28, with `_template` carved out of the "never touched" domain pattern.

- [ ] **Nothing re-runs the structural-changes check or the branch check after a push.** The GitHub Action re-runs only the commit-message checks and the term check, so a clone that opts into hook warnings without PowerShell (`Architecture.md` §6, Script portability) has no backstop for those two. Add them to the Action, or decide the stated gap is enough; a fork that uses branches on purpose would need a way to turn the branch step off. *Judgement.*
- [x] **The hooks refused every commit on a machine without PowerShell,** leaving `--no-verify` as the only way through (relayed from a fork). A clone can now opt into a warning, with each message saying what is re-checked after the push; 2026-12-14.

**References:**

- [x] **Six references cited section numbers that did not match `git-collaboration.md`:** `ROUTING.md` Step 1 and two task-guide lines for the sync check, `scripts/sync-check.ps1`'s header and its diverged message, and `scripts/commit-push.ps1`'s rebase-conflict message. Corrected, with section names, on 2026-10-28.
- [ ] **A Hard Constraint points at a "Folder Map" that does not exist** (`ROUTING.md`, "Do not act on files listed as '(planned)'"). Delete it, or point it at `Architecture.md` §2.
- [ ] **Small reference defects:** `authoring-guidelines.md` cites "`ROUTING.md` §4", which is Step 4; `health-check.md` §3 says "§8's actual test" without naming `authoring-guidelines.md`.

**Setup descriptions:**

- [ ] **`knowledge/flow/first-run.md` is untested in a real new copy** (Turns 60, 74). Its first use is its test: record what it shows, and fix what it gets wrong.

- [ ] **`README.md`'s folder diagram and header disagree with the rest of the template.** The diagram does not match `Architecture.md` §2, and the file has no header line. Replace the diagram with a pointer to `Architecture.md` §2, and add the header. The setup list was replaced on 2026-12-21 (Turn 60).
- [ ] **`Architecture.md` §2's file tree is incomplete:** it lists 2 of the 14 scripts and omits `.githooks/`, `.claude/`, `.github/workflows/`, `.gitattributes` and `.branch-authorization`. Complete it, and consider a check against `git ls-files`.
- [ ] **The example domain lacks the template's structure** (no `## Declarations`). Bring it up to `_template/`, or retire it now that `_template/` exists. *Judgement.*
- [ ] **`repo-mixing.md` does not fully reflect the `Mixable into other forks` declaration:** §6, §11, §12 step 2 and §13 speak of a registry or of Working Constraints, and §2 cites a "copy `example-domain/`" step where the rest of the template says `_template/`.
- [x] **The project-type vocabulary disagrees.** `projects/_template/session-log.md` offered "Migration" and omitted "Multi-phase delivery"; `project-types.md`'s summary table omitted Operational, and its Index numbering was off by one from its sections. All three landed on 2026-10-28.
- [ ] **Routing inputs are described twice, and the two descriptions disagree** (`Architecture.md` §4 and `knowledge/flow/routing-rules.md`). Keep one owner, and have the other point to it.

**Rules and claims:**

- [ ] **`ROUTING.md`'s opening line says not to log or emit STATUS unless asked,** which every later rule contradicts. Scope it to the time before routing is confirmed. *Judgement.*
- [ ] **Step 3's resume rule fires for every System-project request,** since the System project never completes. Define resuming by the request, not by the project's last STATUS. *Judgement.*
- [ ] **The session-start load is large.** `ROUTING.md` and `operating-principles.md` come to about 66,000 characters, and the Hard Constraints are close to a third of `ROUTING.md`. Move explanatory narrative out of the constraints, and keep Version History rows to one sentence. Archiving by size landed on 2026-10-27 (`MarkdownConventions.md` §2, Version History archival). *Judgement.*
- [ ] **`convention-enforcement.md` overstates four claims and has no `ROUTING.md` section.** The overstated rows: knowledge-layer edits "checked indirectly" by the hook, the two append-only rows, "flow files" in §5 where only the core ones are required, and "version and date" where only the version is compared. Separately, the logging hook's scope is narrower than the rule: a new domain, or an edit to a `description.md` or `index.md`, commits without a log entry. Correct the rows, add the section, and decide whether the hook gets its own list. *Partly judgement.*
- [ ] **`STATUS: RETURN TO PHASE [N]` is missing from both lists of signals** (relayed from a fork, Turn 87). `project-types.md` §1 and §2 and `routing-rules.md` (Core Rule 4) use it, and `scripts/validate.ps1` knows it, but `turn-protocol.md` §2 (Universal signals) and the Universal Signal Map in `routing-rules.md` leave it out. Add it to both.

**Checker noise:**

- [ ] **The passed-deadline check reads a date in a file name as a deadline.** Ignore dates inside code spans and paths.
- [ ] **The reference-work registry trips the Index warning by construction** once it has two entries. Exempt it, as `description.md` is.
- [ ] **A malformed turn header escapes every turn check.** Warn on any `## ` line in a session log that mentions `Turn <n>` but does not match the format.
- [ ] **"Title matches filename" (`convention-enforcement.md`, gap 7) would only make noise:** `MarkdownConventions.md` §1 and the templates disagree about titles. Settle the rule first. *Judgement.*
- [x] **The non-ASCII rule was stated more broadly than its check:** the check missed `.claude/hooks/`, and `.claude/hooks/session-start.sh` had non-ASCII lines. On 2026-10-28 the check was extended to `.claude/hooks/` and the file fixed.
- [ ] **Findings that nobody may correct are listed on every run** (relayed from a fork, Turn 87). A committed session-log turn is never edited, so a skipped number, a missing STATUS line (an error) or an unknown signal in one stays in `scripts/validate.ps1`'s output for good. A copy with a long history then never passes, and a new mistake is easy to miss: 25 such findings in one fork. List them while the turn is uncommitted or the newest in its log, and after that only count them, in one line. A reused number stays an error, since it waits for the human's acknowledgement. A first Version History row below 1.0 is the same case: it can be corrected only before the file is committed. Tried in that fork with planted mistakes, and every new one was still reported.
- [ ] **The passed-deadline check looks at the whole line, not at the words before the date** (relayed from a fork, Turn 87). Any past date counts when a deadline word stands anywhere in its line, so in one fork 21 of 21 reports were wrong: the dates said when something was written down. The first open item in this file sets it off as well. A plain "return it by" with a date is missed, because "by" is not on the word list. Count a date only when a deadline word, "by" and "before" included, stands directly before it. On 33 earlier states of that fork's to-do lists, this cut the dates reported from about 1,400 to about 110, and none of the real deadlines reported before was lost. It also settles the item above about dates in file names.
- [ ] **A stored source note is asked for a Version History** (relayed from a fork, Turn 87). `scripts/validate.ps1` asks every document under `knowledge/` for one, including a note kept in a domain's `sources/` folder, such as the text of a label or what a photograph shows. Such a note is a record, not a document with versions (12 warnings in one fork). Exempt `knowledge/domains/*/sources/`, except its `manifest.md`, and say so in `MarkdownConventions.md` §2 (Versioning).
- [ ] **The checker prints the template's name in every copy** (relayed from a fork, Turn 87). `scripts/validate.ps1` opens with `ctxarx - Repo Validation` whatever repository it runs in. Print the name of the repository's folder instead.

### Decisions waiting on the owner

- [ ] **Branch hygiene (optional):** sessions delete their branch once its work lands, and a sweep script lists branches by status.
- [ ] **Whether `Architecture.md` §7's disclosure is enough on its own,** or maintenance needs per-domain staleness dates and a session-start nudge.
- [ ] **Conventions that tell forks to keep a copy of template text,** such as the feedback-log rules in `upstream-sync.md` §7, go stale with nothing to refresh them. Worth a harder look than one sentence.
- [ ] **Whether `projects/[name]/context/` gets a template,** as domains have.
- [ ] **Whether the template offers a home for code that several projects share** (relayed from a fork, Turn 87). Such code belongs neither in one project's `outputs/` nor in `scripts/`, which is system layer, where every change needs a session-log entry. One fork keeps an optional top-level `tools/` folder for it: one folder per family of tools, each with a `README.md` that is its source of truth and its changelog; changed as ordinary project work, without the knowledge layer's approval; no data and no secrets in it. In its first two days of real use the code was updated seven times, each time as an ordinary commit with a changelog row, for a project in another repository.

### Enforcement and knowledge upkeep

These came from comparing this template with a published Claude Code setup that enforces its rules when tools are called and through how its tools are designed. None of them is started. Each needs the owner's decision first.

- [ ] **Enforce some Hard Constraints when a tool is called, not only at commit and push.** `.claude/settings.json` has only a SessionStart hook. So the rules against force-pushing, `--no-verify`, editing earlier turns of a `session-log.md`, deleting tracked files and editing `knowledge/` without approval are only written down until a commit or push happens. The session-log rule is not enforced even then (see the append-only item above). A Claude Code PreToolUse hook could deny the first four. For `knowledge/` edits it could answer "ask", which turns the approval rule into a permission prompt. This would be a fourth layer, for Claude Code only. VS Code + Copilot keeps relying on the git hooks, which stay. Before building, settle three things: how reliably a hook can recognise a command inside a compound Bash line, the ASCII-only rule for scripts (`Architecture.md` §6), and an entry for the new layer in `convention-enforcement.md`. *Judgement.*
- [ ] **Per-claim re-check dates instead of a single age threshold.** Gap 8 in `convention-enforcement.md` §6 (aged `[TIME-SENSITIVE]` claims) is ranked last because there is no data to choose "older than N months". If each time-sensitive claim carries its own re-check date, written when the claim is written (for example `[TIME-SENSITIVE: vendor docs, recheck 2027-04-01]`), no global N is needed. A check like the passed-deadline warning in §5 could then flag claims whose date has passed, and a session-start notice could list them. This is one concrete answer to the decision above about `Architecture.md` §7. *Judgement:* it changes `MarkdownConventions.md` §8.
- [ ] **A named entry type for traps.** Pitfalls that once cost real time ("this command exits 0 but does nothing", or pushing a branch's commits to `main` without checking `main` out) are among the most useful things a fork learns. Today they are scattered through prose, where nothing can list them. Choose between a signal (`[TRAP]`, `MarkdownConventions.md` §8) and a standard section in `knowledge.md` (`authoring-guidelines.md` §3), so that a session, or a later retrieval index, can find them. *Judgement.*
- [ ] **Rank enforcement gaps by observed failures as well.** `convention-enforcement.md` §6 ranks gaps by whether a script can decide them, how badly a violation renders and how likely a fork is to hit one. It never asks whether a violation has actually happened. Add that as an input: for example, a convention broken twice in real use gets a check or a stated reason why not, and the incidents are recorded somewhere. The same reasoning argues against building checks for rules that have never failed. *Judgement.*

### Deferred findings

- [ ] **The rest of relayed finding §1** (deferred 2026-12-14, Turn 46): a current-picks table mapping nicknames to full identifiers in a project's `TODO.md` (3); routing rows naming decided items only generically (5), which depends on (3); and a smaller unconditional load before a Q&A answer (6), only after measuring. Full text: `context/relayed-findings-2026-12-14.md` §1. Re-raise if a fork reports a decision question that `TODO.md` alone did not answer.
- [ ] **A home for structured records** (relayed from a fork, deferred on 2026-10-27; re-raise after the fork's first year-end use, early 2027 at the soonest). Figures that change often and are calculated over (amounts, balances, quantities, dates) fit neither the knowledge layer nor the project layer, so forks keep them as Markdown tables in knowledge documents, where they drift, get totalled by hand and go stale under per-edit approval. The proposed pattern: an optional top-level `data/` folder, one subfolder per data set with a README, a specification, a Frictionless Table Schema and one CSV per table; its own change rule (rows change without approval when a source backs them and are reported in the same turn, the schema only with approval); a validator per data set called from `validate.ps1`; totals computed by script, never in context; a line-ending rule for the data CSVs only. After about two weeks in one fork it had held up: about 30 tables and 11,000 rows, six minor schema versions without a breaking change, about 40 validator rules, a second project adopting it unchanged, documents repointed to the tables, script-computed totals in place of typed ones, and calculations reproducing past official figures in tests. Not yet shown: months of maintenance under unapproved row changes, a first real decision made from the tables, and the change rule holding for anyone but its first owner. When ported, the template ships the folder convention, the change rule and a validator skeleton, never a data set.
- [ ] **Profile routing for several people** (relayed from a fork as a proposal; deferred on 2026-11-02, yes in principle). Every approval rule assumes one operator, and nothing tells a session who is typing, so a second person gets the owner's register. The design, its rules, where it meets this template's Hard Constraints and what a port would ship are in `context/profile-routing-blueprint.md`, kept as a blueprint other forks can borrow from meanwhile. In principle the template takes the rulebook, a switched-off Step 1b, neutral and placeholder profiles, a project-layer registry with a narrow exception to the confidential-information Hard Constraint, and the validator check. The alert relay and the remote lock stay fork-side. Re-raise when a fork reports at least a few weeks of use by a second person.

### Going public

Decided in Turns 61–70 and 77: the template is published with its full history, from a newly created GitHub repository at the same address.

- [x] The licences, CC BY 4.0 and the Clear BSD licence, with the owner's name as copyright holder (Turn 72)
- [x] The "every push publishes" Hard Constraint, and the template rule's one exception for the owner's credit lines (Turn 72)
- [x] A full read and scan of the history; its identity and timezones accepted (Turns 61, 66)
- [x] The owner's local term check over the full history, with the key, before the switch: clean, 2026-12-25 (Turns 66, 73–76)
- [x] The new repository: private until the switch, with the same commits, settings and secrets (Turn 78)
- [x] Phase 4, GitHub's settings (Turn 80):
  - General → Features: Issues, Projects, Wiki and Discussions off
  - Moderation → Interaction limits: limited to repository collaborators
  - Rules → Rulesets: a branch ruleset on the default branch that blocks force pushes and deletion, with no pull-request requirement, since work lands on `main` directly
  - Actions → General: approval required for workflow runs from all outside contributors' pull requests
- [x] The switch to public, 2026-12-25 (Turn 80)
- [x] The first push after the switch: its workflow run started and passed (Turn 81)
- [ ] Renew the interaction limit by 2027-06-25, when it ends, for as long as contributions stay closed: Settings → Moderation options → Interaction limits → Limit to repository collaborators. GitHub allows six months at a time
- [x] A description and topics for the repository's page (Turn 83)
- [x] A notice that the repository is public at the top of every file an AI tool reads first (Turn 83)
- [ ] When contributions open: a contributing guide, and how a pull request from a fork is checked against the term list, which its runs cannot read (Turn 66)

### Fresh-fork setup

A session walks a new copy's owner through this list when they say "set up my copy" (`knowledge/flow/first-run.md`).

- [ ] Confirm the copy is private, and the owner's own rather than a fork if it will hold personal material (`first-run.md` §3)
- [ ] Delete `TEMPLATE.md`, before anything personal goes in
- [ ] Append a turn to `projects/system/session-log.md` marking where this copy's own record starts, and replace this file's template items with the copy's own (`first-run.md` §4 step 5)
- [ ] Add the System Maintenance Pass and `projects/system/upstream-baseline.txt` (`knowledge/flow/upstream-sync.md` §2)
- [ ] Replace `knowledge/domains/example-domain/` with your first real knowledge domain
- [ ] Replace `projects/example-project/` with your first real initiative project
- [ ] Update ROUTING.md Step 2 routing table — replace placeholder rows with your domains and projects
- [ ] Update `AGENTS.md` — replace `[Project Name]` with your initiative name
- [ ] Delete placeholder content once replaced (`example-domain/`, `example-project/`)
- [ ] Confirm `.branch-authorization`: keep it as your own standing consent, with your own date, or delete it (`Architecture.md` §6 step 11)
- [ ] Human validates all knowledge domain content before it is relied on in active projects

---

## Backlog — Context-Engineering / Industry-Tooling Exploration

Ideas motivated by comparing this repo against how the AI industry names and builds "context engineering" (RAG, vector search, MCP, agent memory services). Not started — nothing here is scheduled. Retrieval is the item with the most appetite behind it.

### Retrieval (RAG) beneath routing — highest priority

Design basis: a retrieval recommendation written in a separate project. It is not stored here; what this template needs from it is summarized below. Its own advice is to prototype it as a standalone project over public texts first, then bring it here with measurements. Building it here is system-layer work, routed to this project and passed on to forks through upstream sync.

**Principles the design rests on:**

- **Routing first, retrieval second.** `ROUTING.md` still picks the domains; search runs only inside them. Searching all domains is an explicit, stated choice.
- **Retrieve to locate, read to answer.** A result is a pointer (path, heading path, line range, indexed commit). The session opens and reads that section before relying on it. No answer rests on a snippet alone.
- **The gain is what routing never loads:** `sources/` and `library/`, which Step 4 opens only when a task names the file. Long `knowledge.md` files also become searchable section by section, and across domains.
- **Markdown stays the source of truth.** The index is derived, disposable and gitignored, rebuilt by a script.
- **Read-only.** Retrieval never writes to the repo. The knowledge layer still changes only through `[FLAG FOR KNOWLEDGE UPDATE]` and human approval.
- **Hybrid search: keyword plus meaning.** Exact terms (§ numbers, names, dates) matter as much as paraphrase and cross-language matching.
- **Status travels with the text.** `[OUTDATED]`, `[CONTRADICTS]`, ❌ and struck-through text are carried as metadata, so superseded content cannot come back as current. Otherwise a naive index would serve a struck-through false claim as fact.
- **Exclude at index time, don't filter at query time.** `Sensitive throughout: yes` domains, sections holding `[SENSITIVE]` claims, a restricted-tier companion repo, `incoming/`, `temp/` and session logs stay out by default. Session logs are excluded because they are full of superseded drafts and decisions.
- **A disagreement between a curated claim and its primary source is a finding, not something the retriever resolves.** It becomes a `[CONTRADICTS]` signal or a knowledge flag. An incomplete one-line summary relied on over its primary source can mislead live work.
- **Opt-in per fork,** documented as an optional pattern (`knowledge/flow/retrieval.md`), like `restricted-tier.md`. A fork without it works exactly as today.
- **Local first.** Local embeddings by default. A cloud backend is a per-fork decision, never for sensitive domains.
- **Measure before trusting.** A per-fork test set of real questions, each with the section that should be found (hit@5, mean reciprocal rank), compared against routing alone. Stop at the phase where the numbers stop improving.

**Archive and fallback** (added 2026-12-26; three parts of the design, not started). Search acts as a librarian, not an expert: it says where to look and never supplies the answer.

- [ ] **An archive level, below `sources/` and `library/`.** A home for messy material nobody will curate up front: unsorted, possibly outdated or contradicting itself. The two existing levels have entry requirements (`knowledge/domains/authoring-guidelines.md` §9) that such a pile would undermine. Entry to the archive is easy, and its authority is none: a passage from it is a lead to check, never a fact to rely on, and an answer that uses one says it is unconfirmed and names the document and place. The template carries only the rules and the optional tool, never archive content. *Still to decide:* where the archive lives (tracked, git-ignored or outside the repository), and how sensitive material is kept out of it or out of the index. Also touches `authoring-guidelines.md` §9 and `Architecture.md` §2.
- [ ] **Rules for when to search.** Routing runs first, and curated knowledge that answers the question is the answer. Search the lower levels when routing finds nothing or only part of the answer; before saying that nothing is known; when the answer has real consequences (legal, financial, health); and when the human asks. The third is a cross-check, not a fallback: a summary with a gap looks just like a complete one, so waiting for routing to fail catches only the obvious gaps. A disagreement is shown to the human with both sides. This lowers the risk of a silent miss and does not remove it, since search misses things too.
- [ ] **Turn finds into curated knowledge.** When a passage found by search matters and has been read in its original, the session proposes adding it to the domain, with its citation, through the usual `[FLAG FOR KNOWLEDGE UPDATE]` and human approval. Routing then answers the question next time. A find that keeps recurring also points to a missing routing row or index entry.

**Phases** — each has value on its own:

- [ ] **Phase 0 — Decide and draft.** Settle the open questions below; draft `knowledge/flow/retrieval.md` as Review Pending
- [ ] **Phase 1 — Keyword-only index.** SQLite FTS5 over knowledge, system-file and library tiers; heading-aware chunks with metadata and stable IDs; command-line search. No embeddings, nothing leaves the machine. May be enough for a small fork
- [ ] **Phase 2 — Primary sources.** Text extraction from `sources/` PDFs; legal sources chunked by legal unit (article, §, paragraph) with a citation key per chunk
- [ ] **Phase 3 — Hybrid search and measurement.** Local multilingual embeddings, vector search beside keyword search, rankings merged; the test set and a first comparison against routing alone. The retrieval test-harness item below is the prerequisite
- [ ] **Phase 4 — Interface and rules.** The read-only MCP server below, with a command-line fallback; the rule changes listed under "Touches" below

**Touches, when built:** `ROUTING.md` Step 4 (retrieval may locate passages inside routed domains; `sources/`/`library/` become "never loaded wholesale, passages may be retrieved with a citation"); `turn-protocol.md` (a turn that used retrieved passages lists them, as an audit trail); `operating-principles.md` (read-only; mismatches are flagged, never silently resolved); `MarkdownConventions.md` §8 (signals are now machine-read, so a sensitivity classification kept only in a domain's local legend is invisible to the indexer — the same blind spot §8 already records); `validate.ps1` and `pre-commit-check.ps1` (index folder gitignored and never committed, excluded paths absent from the index manifest, staleness warning); `.gitignore`; `convention-enforcement.md`; `health-check.md` (optional check that sampled `[VERIFIED: source]` claims still match their cited passage); `README.md`, `Architecture.md`.

**Open — logged now, to decide later:**

- **Python as a dependency.** Indexing and the MCP server need Python (PDF extraction, embeddings, sqlite-vec), but `Architecture.md` §6 requires the PowerShell scripts and hooks to keep working on a machine without it. The design also suggests rebuilding a stale index from the session-start hook, which would make the hook depend on Python. Options include an optional `scripts/retrieval/` folder with a pinned `requirements.txt`, a hook that checks for Python and skips silently, or no hook involvement at all (manual or scheduled rebuilds only). Whatever is chosen, new PowerShell and shell scripts follow the ASCII-only rule; Python scripts are outside it
- **Where to build first:** a template feature here, or a standalone prototype first (the design's own recommendation)
- **Cloud embeddings:** local only, or a per-fork cloud backend for public corpora
- **Project files:** whether `projects/*/context/` and `outputs/` are indexed, as a lower-authority project tier. Recommended: not at first
- **What scripts can enforce.** Only gitignore, exclusions and staleness can be checked by scripts. Reading the passage before relying on it, and citing it in the turn, rest on sessions following the rule — record that honestly in `convention-enforcement.md`
- **A related rule to consider:** a rule that the knowledge layer is authoritative downward, so a primary-source mismatch is raised rather than resolved locally. Worth adding alongside retrieval

### Other items

- [ ] **MCP server for this template — read-only first.** Start with the retrieval tools: `search(query, domains?, tiers?, k?)`, `read_section(path, heading)` and `index_status()`, all read-only, configured through a project-level `.mcp.json` (Claude Code) and `.vscode/mcp.json` (Copilot; check current file names when building). Keep the design open to broadening later: routing tools such as `route_request` or `load_domain_section` are also read-only and a natural next step. A write tool such as `raise_flag` is a separate decision, since it would be the first thing outside a session's own turn that writes to the repo, and needs its own look at the human-approval and logging rules first. The reasoning: it adds a deterministic interface on top of routing without changing how routing decisions are made. See the self-hosting note below before standing one up.
- [ ] **Retrieval test harness.** A small labeled set of cases — request text paired with the Step 2 project match and Step 4 domain/section match a human would expect — run automatically. Directly closes the "no eval harness" gap. It is also the "routing alone" baseline that Phase 3 above needs; the passage-level test set (hit@5) extends it rather than replacing it.
- [ ] **(Separate practice project, not a change to this template itself) LangGraph / memory-as-a-service exploration.** Mem0/Zep/Letta integration, or a LangGraph reimplementation of the `ROUTING.md` steps as an executable graph. Deliberately scoped as its own standalone project that borrows this template's ideas rather than editing its files — it fights this template's audit-first, human-gated design harder than the items above, and real forks depend on the template's stability as-is.

**On self-hosting the MCP server for other AI sessions to use, not just this one:** worth doing eventually, but scope the first version to personal or team hosting — a machine or server under your own control, used by your own sessions across your own forks — rather than a broadly-reachable public service. A publicly reachable server is real infrastructure (uptime, auth, rate limiting) and a real leak-surface risk for any fork that also holds a restricted-tier companion repo with genuinely sensitive content — a routing server has no business ever being the thing that exposes that. "Other AIs using it" in practice means it being configured as an MCP connector wherever those sessions run — that doesn't happen automatically just because a server exists somewhere. Start narrow, broaden only once the private version has proven itself.

---

## Done

- [x] Guided first run for a new copy (2026-12-21): `knowledge/flow/first-run.md`, its routing row, the session-start banner hint, a standalone private copy recommended over a fork, and the README setup list (Turns 59–60)
- [x] Two findings relayed from a fork applied (2026-12-14): an opt-in warning for hooks without PowerShell, and `AGENTS.md` as every tool's entry point (Turns 35–36, 47–48, 55–56)
- [x] Four findings relayed from a fork adopted and applied (2026-12-14): every routing row that applies, paired work across two forks, closing a session mid-project, renaming; status update for the fork in Turn 53 (Turns 37–38, 43, 51–53)
- [x] Eleven findings relayed from a fork decided (2026-12-14): §2–§11 adopted, §1 in part with the rest under Deferred findings; per-finding status in `context/relayed-findings-2026-12-14.md` (Turns 34, 40, 42, 44, 46 and 50).
- [x] System project created (2026-10-20)
