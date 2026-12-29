# Repo Mixing

Version 1.2 | 2026-12-29 | Production

---

## Document Purpose

An **optional, opt-in** pattern for a person running more than one fork of this template — one per initiative — who wants a single session to deliberately draw on two or more of their own forks at once, without collapsing them into one repo or standing up a permanent link between them. Example: a "volunteer project" fork and a "small business" fork, mixed for one session to bring bookkeeping knowledge from the business into the volunteer project's budget. Adopt what follows only if §2 describes your situation.

This is a different problem from the companion-repository pattern (`restricted-tier.md`): that one exists to enforce a hard access boundary between a public repo and one holding real third-party sensitive material. Repo mixing is about convenience between repos the *same person* already fully owns and can already read end to end — the problem here is routing discipline and sensitivity discipline, not access control.

---

> **Routing check:** This file describes a structural extension a fork adopts deliberately, not something any session should build unprompted. Do not create any of the structure below without explicit human confirmation — same Plan-first discipline as any other structural change.

> **Edit guard:** This file lives in the base template. Changes to it, in the template itself, are system-layer work — route to `projects/system/` and record the change in `session-log.md` before editing. A fork *adopting* this pattern is not editing this file; it is following the procedure it describes, across its own repos.

---

## Index

1. [Why This Exists](#1-why-this-exists)
2. [Should Your Forks Adopt This?](#2-should-your-forks-adopt-this)
3. [The Core Design: Home and Guest](#3-the-core-design-home-and-guest)
4. [The Hard Constraints](#4-the-hard-constraints)
5. [Declaring the Mix](#5-declaring-the-mix)
6. [What Guest Content Is Even Mixable — the Export Registry](#6-what-guest-content-is-even-mixable--the-export-registry)
7. [The Sensitivity Gate](#7-the-sensitivity-gate)
8. [Restate, Never Link](#8-restate-never-link)
9. [The Mixing Log](#9-the-mixing-log)
10. [Mounting Mechanics](#10-mounting-mechanics)
11. [Naming Collisions](#11-naming-collisions)
12. [Worked Example](#12-worked-example)
13. [Setup Checklist](#13-setup-checklist)
14. [Paired Work: One Task, Two Forks](#14-paired-work-one-task-two-forks)
15. [Competencies: Know-How Lent to Every Fork](#15-competencies-know-how-lent-to-every-fork)
16. [Version History](#16-version-history)

---

## 1. Why This Exists

The base template assumes one repo = one `ROUTING.md` = one routing authority for a session (`Architecture.md` §4). That assumption holds even once someone runs several forks side by side, because nothing in the base design says what happens when a second fork's files are also sitting on disk. Left unaddressed, that gap produces real ambiguity the moment two forks are both reachable in one session: which `ROUTING.md`'s Hard Constraints govern, which repo's `session-log.md` gets the turn, which repo's branch-default policy applies, and — the sharpest problem — whether a fact tagged `[SENSITIVE]` in one fork's domain (written expecting it to never leave that fork) is safe to restate in a completely different fork with a different downstream audience.

That last problem is not hypothetical. A fork for a volunteer project may eventually be shared with the other volunteers; a fork about someone's job may hold an employer's confidential internal data. The same person owns both, but "the same person can read it" and "it's fine for this content to end up in that fork's permanent, append-only session-log" are different questions. This document exists to answer both the routing-authority problem and the sensitivity-crossing problem with one procedure, instead of leaving each mixing session to improvise.

---

## 2. Should Your Forks Adopt This?

| Signal | What it suggests |
|---|---|
| You run one fork and have no plans to mix it with another | Don't adopt this — nothing here applies. |
| You occasionally want to paste a fact from one fork into another by hand, once in a while | Just do that. This document is for repeated, deliberate, in-session mixing, not a one-off copy-paste. |
| You run multiple forks that are each too large to fold into the other as a knowledge domain (per `Architecture.md` §6 step 4's normal "copy `example-domain/`" path), and you want to combine them for specific sessions on demand | Adopt this. |
| One of the forks you'd mix in holds content that would be a problem if it surfaced in the other fork's permanent record | Adopt this — §7's sensitivity gate is exactly for this case, and skipping this document is how that content ends up somewhere it shouldn't. |
| Some work lives in two of your forks at once, and a session updates both | Adopt §14, paired work. It needs only §14 and, for anything that crosses between the two, §6–§9. |

The volume/reach test: would content really need to move from one fork into another's durable knowledge or session-log more than once? If it's genuinely a single fact, restate it by hand and move on — you don't need a documented procedure for that. If it's a recurring need across sessions, this is the pattern.

---

## 3. The Core Design: Home and Guest

Exactly one fork is **home** for a mixing session — it owns `ROUTING.md` Steps 1–4, its Hard Constraints govern the whole session, its `projects/[name]/session-log.md` receives the turns, and it is the only repo anything gets committed to. Every other fork present is a **guest** — read-only for that session, consulted for its knowledge, never written to.

This is a direct generalization of the single-authority principle `restricted-tier.md` §11 already states for a companion repo ("routing/processing logic isn't itself sensitive content... centralizing routing costs nothing") — extended here from an asymmetric access-gated pairing to a symmetric one between peer forks. The reasoning is the same either way: two live `ROUTING.md` files claiming authority over one session is not a state this system's routing discipline has any way to resolve, so it must never be allowed to arise. Home/guest is declared, not inferred (§5) — a session does not get to decide for itself which fork is "in charge" based on which one the request seems more about.

Home is a per-session choice, not a permanent designation. The same two forks can swap which is home from one session to the next, depending on which project the work actually lives in.

Work that lives in two forks at once, rather than one fork drawing on another, is paired work (§14): each fork governs its own writes, and neither is a guest. A competency is a third case (§15).

---

## 4. The Hard Constraints

Put these in home's own `ROUTING.md` Hard Constraints once adopted (adapt names, keep the structure):

- **A guest repo is read-only for the whole session.** No commit, no `session-log.md` turn, no knowledge-layer edit ever lands in a guest repo during a mixing session. If something belongs in the guest repo, say so and stop — that's a separate session with the guest as home, not an in-session write.
- **A guest repo's content does not cross into home's output — chat responses, session-log turns, or committed files — beyond what §6's export registry lists as mixable, and even then only after §7's sensitivity gate.** Untagged or unlisted guest content is not fair game just because it was technically readable once the guest repo was mounted.
- **Nothing from a guest repo is ever committed to home as a live cross-repo reference (a relative path into the guest's checkout, a submodule pointer, a "see `[guest-repo]/knowledge/domains/x`" citation meant to be resolved later).** See §8 — restate, don't link.
- **Home's own Hard Constraints govern the session in full**, including its branch-default policy, secret-handling pause-and-ask rule, and system-layer logging requirement. A guest repo's Hard Constraints are not binding on this session's actions — they're not even necessarily consistent with home's (different branch-default policy, different sensitivity-tag conventions) — but its Working Constraints on specific domains (§7) still describe what that content actually is and should still be read and honored when deciding what's safe to pull.

---

## 5. Declaring the Mix

At the start of a session that will mix repos, before Step 1 of home's `ROUTING.md` completes, state explicitly:

- Which fork is **home** for this session. Exactly one — never a set, never "whichever one turns out to matter most."
- Which fork(s) are **guest**, and roughly why each is being brought in (which project or topic it serves).

This is always a human statement, not something a session infers or self-assigns. The signal that a repo is *technically reachable* (mounted, cloned, sitting in the same workspace) is not the same signal as "declared for this mix" — a session with three forks checked out for unrelated reasons has zero guests until a human names one. If home isn't stated and more than one fork's files are reachable, ask which one is home before doing anything else — the same "ambiguous, ask one question" discipline `ROUTING.md` Step 2 already applies to an unmatched request. Do not guess home from whichever repo's directory the session happens to be sitting in; that's an artifact of how the environment mounted things, not a routing decision.

**With three or more forks present**, declare each guest individually rather than as a block — "guest: the business fork, for its suppliers domain; guest: the finance fork, for its budgeting domain" — not "the other two are guests." Two reasons this matters more as the guest count grows: first, §6's export registry and §7's sensitivity gate are evaluated per guest, against that guest's own domain scope and tagging conventions, which can differ fork to fork — a blanket declaration invites treating all guests as equally reviewed when they aren't. Second, a fork reachable in the session but never named as a guest stays exactly as off-limits as if it weren't mounted at all — being on disk is not itself a declaration, however many forks that turns out to be true of at once.

Once declared, Step 1's sync-check (`ROUTING.md` Step 1) should run for every mounted repo, home and guest alike — staleness in a guest is exactly as real a risk to trust as staleness in home, since Step 4 loads content from it the same way.

---

## 6. What Guest Content Is Even Mixable — the Export Registry

Not everything in a guest repo should be assumed fair game just because it's readable. Each fork that expects to ever be a guest should mark, in its own domain registry (`knowledge/domains/index.md` in the standard layout — the registry that actually plays this role if a fork's structure diverges, per §11), which domains are meant to be pulled into another of the same person's forks. A domain absent from this list is not mixable by default, the same way `restricted-tier.md` §4 treats an unnamed file as off-limits by default.

A minimal way to mark this without inventing new machinery: add a `Mixable into other forks` line to the domain's `## Declarations` section — a registered set of standing per-domain decisions, defined in `knowledge/domains/authoring-guidelines.md` §3. Domains that were never written with any outside audience in mind should default to **not mixable** until someone deliberately reviews and marks them otherwise — which is exactly what an absent declaration means, and the same "not yet reviewed, not cleared" posture §7 applies to untagged content.

---

## 7. The Sensitivity Gate

Apply this at the point of pulling content across, not afterwards. Mixing into another of your own forks is a lighter-stakes version of handing content to an outside recipient — content still leaves the repo it was written for — not a stakes-free one, because two forks can have genuinely different downstream audiences.

- **`[SENSITIVE]`** (`MarkdownConventions.md` §8) — pull across only the specific claim the task actually needs, never the whole section it sits in. Lean toward less. A follow-up question is always available; a fact already restated into another fork's permanent, append-only session-log is not easily un-said. If the task appears to need a tagged claim whose loss of context would matter — anything a reader could act on directly, such as a credential, an account identifier, a medical detail, or a third party's private circumstances — stop and name that specific claim to the human rather than deciding it either way yourself.
- **Untagged content** — not automatically safe. An untagged claim has not been reviewed and cleared; it has simply never been assessed. Apply the same judgment as if it carried a tag, and default to leaving it where it is.
- **A guest fork with no sensitivity tagging at all** (many forks won't have any) — fall back to the base `ROUTING.md` Hard Constraint every fork already has: pause and ask before writing a secret, credential, or confidential detail into any tracked file. That gate does not go away just because the content is moving fork-to-fork rather than person-to-outsider.

**Do not read an Executive Summary as pre-cleared.** `MarkdownConventions.md` §8 requires tagged content to sit in a named section rather than in the sections `ROUTING.md` Step 4 loads by default, which makes "just take the Executive Summary" a tempting shortcut for a cross-fork pull. It is not a substitute for this gate: the rule is unenforceable mechanically, a guest fork may predate it, and the one real violation observed carried no tag at all because that fork classified sensitivity per section rather than per claim.

**If a guest fork has adopted a stronger tier than `[SENSITIVE]`** — some do, marking a subset that must never leave the repo under any circumstances — that fork's own tier governs what crosses, and nothing at that tier is pulled by default. Read that fork's own conventions for what its tier means; this document does not define one, and a fork's local extension is not something home may reinterpret.

---

## 8. Restate, Never Link

When mixing surfaces something durable enough to belong in home permanently — not just used in this session's conversation, but worth keeping — write it into home's own tracked files (a project's `context/`, or a domain's `knowledge.md` via the normal `[FLAG FOR KNOWLEDGE UPDATE]` gate), re-expressed in home's own words. Never leave a live pointer into the guest's checkout as the durable artifact.

The rule: never duplicate the other fork's content, and if a fact from it is needed, state it directly, re-confirmed rather than copied as a live cross-reference, because the other repo stays fully independent. The reasoning: a guest repo is not guaranteed to be mounted next to home on every future machine, for every future collaborator, or in every future session — a link that only sometimes resolves is worse than a restated fact that always does. Restating also forces the §7 sensitivity pass to actually happen at the point of writing, rather than being silently deferred by a link that "will get reviewed later, whenever someone follows it."

---

## 9. The Mixing Log

Once a mixing session has pulled anything durable into home (per §8), record that it happened — not the content itself — in home's `projects/system/mixing-log.md`. One row per **(session, guest, destination)** that produced a durable write, appended chronologically, never edited (same append-only spirit as `session-log.md`, though this file isn't subject to the turn-protocol machinery — a plain running table). Columns: date, guest repo, domains/sections drawn from, the home project or domain the content landed in, and a one-line note on any `[SENSITIVE]` content included, or content that was flagged and declined.

A session mixing more than one guest gets one row per guest that actually contributed a durable write, not one merged row — a guest that was declared but never ended up contributing anything durable doesn't get a row at all. This keeps the log answerable per-guest later ("what has ever crossed from this one fork specifically") without having to parse which part of a combined row came from where.

Create the file, with a header row, the first time this procedure actually produces a durable write — don't pre-create it speculatively. A session that only used guest content transiently in conversation, without writing anything durable into home, doesn't need a log entry.

---

## 10. Mounting Mechanics

Deliberately left environment-agnostic. Unlike the companion-repository pattern, there is no access-control reason here to couple the two repos structurally (no submodule requirement) — both are already fully readable by the same person, and a submodule pinned per pairing doesn't scale once someone runs three or four forks they mix in different combinations. What actually matters is only that Step 1 (§5) can tell more than one fork's files are present and ask which is home if that isn't already stated.

In practice, "mounting" is whatever gets both checkouts onto the same session's disk: a multi-root editor workspace, sibling clones in the same environment, or an agent environment's own repo-attach mechanism. None of these needs to be codified here — Step 5's declaration is the actual mechanism; how the files got there first is incidental.

---

## 11. Naming Collisions

A guest fork's structure is not guaranteed to match home's — one fork may use the standard `knowledge/domains/[name]/` layout while another, developed against the same template, uses fixed top-level areas of its own instead, because a generic domain folder fits its subject matter worse. §6's export registry lives wherever a given fork's own domain/area index actually is — don't assume the standard path.

When citing guest content in home's own output (a chat response, a session-log turn, a restated fact's provenance note), qualify it with the source repo's name — `guest-repo:domain-name`, not just `domain-name` — since a bare domain name is not guaranteed unique once more than one fork is in play, and a future reader of home's session-log shouldn't have to guess which repo a name came from.

---

## 12. Worked Example

Home: a community-event fork (a project organising a neighbourhood fair). Guest: a small-business fork, brought in because its suppliers domain holds relevant material — which vendors can deliver to an outdoor site, say, and on what notice.

1. Declare the mix (§5): home is the event fork, guest is the business fork, purpose is choosing vendors for the fair.
2. Check the business fork's export registry (§6) for its suppliers domain's mixing posture. If the domain's Working Constraints mark ordinary content as shareable but a specific appendix (e.g. confidential negotiated prices) as more sensitive, that split is the whole point of §7 — which vendors deliver where is very likely fine, the price appendix is very likely not, and they don't get the same treatment just because they live in the same domain file.
3. Pull across only what the stated purpose needs (§7) — delivery options and lead times, not an unrelated dispute history sitting in the same domain.
4. Restate it into the event fork's own project `context/` (§8) in the event fork's own words, sourced-but-not-linked back to the business fork.
5. Log the mixing session (§9) once anything durable actually landed.

Nothing here required merging the two forks, moving the business fork's content permanently into the event fork, or building any new tooling — the procedure is the guardrail, not a system to stand up.

---

## 13. Setup Checklist

1. Decide which of your forks will ever act as home, and confirm each fork that might be a guest has (or is willing to build) an export registry entry per §6 for the domains it's willing to lend.
2. Add the Hard Constraints (§4) to each fork's own `ROUTING.md` — every fork that might ever be home needs them, since the constraint is about what a session does when it becomes home, not a property of the guest.
3. §7 applies as written to any fork using `MarkdownConventions.md` §8's `[SENSITIVE]` signal — it reuses that tagging as-is, and nothing further is needed. If a fork you'll mix has no sensitivity tagging at all, decide now whether to add it or to rely on the base secret/confidential-detail Hard Constraint as the fallback (§7, third bullet). If a fork has extended §8 with a stronger tier of its own, note that too: §7's last paragraph defers to that fork's definition rather than reinterpreting it.
4. Create `projects/system/mixing-log.md` in each fork that will ever be home, the first time §9 actually needs it — not before.
5. If any domain should default to **not mixable** (per §6's default-closed guidance for content never written with an outside-fork audience in mind), mark that explicitly rather than leaving it to be inferred later under time pressure.

---

## 14. Paired Work: One Task, Two Forks

Everything above assumes one fork draws on another: home writes, guest is read. Some work is different. It lives in two of the same person's forks at once, and is done in both, for example when one fork holds a method and its tools while another holds the question and its findings, or one holds the facts about something physical while another holds what is built on them. A session doing such work writes to both forks. Neither is a guest, and treating one as a guest would leave half the work unrecorded.

**Declaring it.** Paired work is declared by the human the same way as a mix (§5): which two forks, and what the work is. A routing row in either fork can make that declaration standing for one kind of task (below). Reachable is still not declared.

**Each fork governs its own writes.** One routing authority per write, not per session:

- A change to a fork follows that fork's own `ROUTING.md`, Hard Constraints and system-layer discipline: its branch default, its secret-handling pause, its logging rule.
- Each fork's own `session-log.md` records the work done in that fork. Neither log records the other's changes; a turn may name the other fork's turn that did the matching work.
- Where the two forks' rules differ, the stricter one governs anything both are involved in, such as text that will appear in both.

**What still applies between them.** Content that crosses from one fork's files into the other's is mixing, and §6–§9 apply to it as to a guest: the export registry, the sensitivity gate, restate rather than link, and the mixing log. Paired work loosens none of them. It changes who writes where, not what may cross.

**The routing-row pattern.** Each fork carries a Step 2 row for the paired task, and the two rows match:

1. The row names the other fork and exactly what to load there (a project's `TODO.md` and the last turns of its `session-log.md`, or a domain's `description.md`). This is a routing instruction, read only when the other fork is present; it is not the durable cross-repo reference §8 forbids, which is a fact left as a pointer instead of being restated.
2. It says which side owns what: for example, "the method and its tools live in the other fork; this fork owns the question and the findings."
3. If the other fork is not in the session, the session says so and asks the human to attach it before doing anything beyond orienting. An agent environment that can attach a repository itself may request it. Without this line a session carries on with half the context and does not know it.
4. A change to one fork's row is mirrored in the other's in the same session, or the gap is recorded in the other fork's TODO for the next session there.

**When it ends.** When the paired task ends, both rows are removed or retired together, each under its own fork's rules.

---

## 15. Competencies: Know-How Lent to Every Fork

A competency is a small repository that holds the know-how of one field, such as web design, for use from any fork. It is named `cmparx-<field>`, and its `COMPETENCY.md` opens with `type: competency` and what it covers. It is written to be lent and to be added to, so it is neither a guest (§3) nor half of paired work (§14): it owns no part of the task, keeps no session log, and never runs a session.

- **Using it needs no declaration.** The row in `ROUTING.md` Step 2 is a standing one, where §5 asks for one each time. The human can leave a competency out by saying so.
- **Home outranks it.** Where the two disagree about the work, home's rules, decisions and stack hold.
- **Sessions write to it.** The read-only rule in §4 is for guests. A lesson goes in as soon as it is noticed, by the rules on the competency's own first page and in a commit of its own there. Home's logs need not mention it.
- **Only the general lesson crosses.** It says what was learned, never for whom: no names, nothing that points to this fork or its people, and nothing `[SENSITIVE]` (§7).
- **What home keeps from it is restated,** never linked (§8).
- **Several may be at hand.** Open only those whose first lines fit the work.

---

## 16. Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-12-14 | New §14, paired work: one task in two forks, each governing its own writes, with a matching routing-row pattern; §2 and §3 point to it. |
| 1.2 | 2026-12-29 | New §15, Competencies: a third kind of second repository, used without declaring it and written to by the sessions that use it. |
