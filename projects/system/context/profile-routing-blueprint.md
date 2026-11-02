# Profile Routing Blueprint

Version 1.0 | 2026-11-02 | Draft

---

## Document Purpose

The design of a deferred proposal: letting a session recognise which person it is working with and adjust its register. Relayed from a fork, rewritten as a general case. It is not adopted and is not a rule anywhere in the template. It is recorded here so a fork that expects more than one person can borrow from it now.

> **Not a rule.** Nothing here applies to any session. A fork that builds from this does so in its own repository, under its own system-layer discipline. Decision and re-raise point: `projects/system/TODO.md`, Deferred findings.

---

## Index

1. [The Problem](#1-the-problem)
2. [Components](#2-components)
3. [Design Rules](#3-design-rules)
4. [Where It Meets This Template's Rules](#4-where-it-meets-this-templates-rules)
5. [What a Template Port Would Ship](#5-what-a-template-port-would-ship)
6. [What Would Reopen It](#6-what-would-reopen-it)
7. [Version History](#version-history)

---

## 1. The Problem

The template assumes one human operator. Every approval rule, every "ask the owner" and every standing authorisation names that one person, and nothing tells a session whether the person typing is actually them. Once a second person uses a fork (a partner, a colleague, a client, an adviser, or the next owner after a succession), the session talks to them in the owner's register, raises the owner's matters unprompted, and has no stated way to treat anyone else's approval as counting.

Other files cover neighbouring cases but not this one: `knowledge/flow/git-collaboration.md` covers several people pushing to one repository, and `knowledge/flow/external-review.md` covers outside parties who confirm a finding, not ones who use the session.

---

## 2. Components

As built in the relaying fork over two days and tested only in isolation, not yet with a second person:

1. **A rulebook** in `knowledge/flow/`, generic, with no personal content: which identifiers count, a one-time introduction, applying a profile, a neutral fallback, switches, an alert on clearly malicious use, and stated limits.
2. **A routing step, Step 1b,** between sync and request matching, so "all four steps" still holds. Each session loads a short profile list and one profile, about 25 lines, and the full rulebook only when it is needed.
3. **A profile domain,** owned by the fork: a repository-wide switch, and one profile per person and per outside role (professional adviser: strictly objective; care provider: plain and practical; other). Each profile has its own switch, an approver flag, and settings for language, tone, depth and emphasis, plus an optional first-session welcome.
4. **An account registry:** service, account, profile, how the match was established, dates, and an optional dated note of who the person said they are and what they came for. Never a work log. Sessions add rows without approval, from the person's own answer.
5. **A git-ignored machine marker** for setups that show the model no account.
6. **Validator checks** for the registry and its profile IDs.
7. **An optional alert mechanism:** a script; a small relay page on a web host that emails one fixed recipient; local records written only when the email fails; and a session-start check that lists unacknowledged records to approvers only.

---

## 3. Design Rules

Each was decided by the relaying fork's owner and is worth keeping in any build of this:

- **Behaviour only.** It is never authentication or authorisation. Having access to the repository means being authorised: never police it, never ask for proof, never withhold anything because of who someone is or says they are. A profile changes what is volunteered, not what is answered.
- **Never loosen a rule.** Hard Constraints, sensitivity tags and any domain's own handling rules win over a profile.
- **No assumptions from identifiers.** Only an exact match of service plus account counts. A username that merely resembles someone gets an open "who am I talking with?" with no name offered. Git identity counts for nothing, since environments share it.
- **One introduction per account, never again.** "Rather not say" is recorded too, so the account is not asked twice.
- **Unobtrusive, not secret.** The session never announces a profile, but explains it plainly when asked.
- **Anyone may choose any profile for their session,** for example someone else using the owner's account. No proof, nothing written down.
- **Approver profiles count as the owner** wherever a rule names the owner, standing authorisations included, so no rule needs rewording.
- **An alert must work from a copy outside the household or team, or it is useless.** A relay whose address and token live only on the owner's machines cannot be reached from a stranger's copy, and a fallback through the code host would tip that stranger off. The fork's fix: commit the relay's address, accept alerts without a token, rate-limited, to a recipient fixed on the server; write the local record only when the email fails; never use the code host. A token stays optional, to label alerts from configured machines.
- **An alert channel protects nothing until it is live.** Until an approver records the relay as verified in a small committed state file, the fork is not shared with anyone and does not leave its home remote, as a Hard Constraint. Four layers back it: the pre-push hook refuses any other remote; the session-start check and the validator report any other remote; and a CI check fails if the repository is public, a fork, has forks, or runs anywhere but home. Remote URLs are compared as host, owner and repository, so https, ssh, scp-style and a cloud session's local git proxy all match. Access granted in the code host's settings is out of every script's reach, which is why it is also a Hard Constraint.

---

## 4. Where It Meets This Template's Rules

Found when the proposal was checked against the template on 2026-11-02. A fork building from this blueprint should settle each one in its own rules.

- **Registry rows without approval meet the confidential-information Hard Constraint** (`ROUTING.md`), which forbids writing another party's personal information into a tracked file without pausing first. A change rule for the registry is not enough: the constraint itself needs a narrow, explicit exception, limited to an account identifier and what the person chose to say about themselves for this purpose, tagged `[SENSITIVE]`.
- **The approver flag decides tone and routing, not control.** Since anyone may choose any profile without proof, anyone can choose an approver profile. That is no weaker than a single-operator setup, where whoever types counts as the owner, but the rulebook should say so plainly rather than imply a gate.
- **The remote lock is fork-only.** The template exists to be copied and may be published, so a check that fails on a public repository, a fork or forks cannot apply to it.
- **Load cost.** The session-start load is already an open concern (`projects/system/TODO.md`). Step 1b should cost nothing while the repository-wide switch is off.

---

## 5. What a Template Port Would Ship

Decided in principle on 2026-11-02, to be built only after the relaying fork reports real use:

- **Ships:**
  - the generic rulebook in `knowledge/flow/`;
  - Step 1b, which does nothing unless the switch is on, and a Standing Rule;
  - a profile-domain template with the neutral profile, placeholder outside-role profiles and a blank person-profile skeleton;
  - the registry as a small table file in the project layer, whose existing append-freely rule covers new rows, with the Hard Constraint exception in §4 (it can move to a structured-data layer if one is ever adopted);
  - the validator check;
  - the machine marker's `.gitignore` line.
- **Stays fork-side:**
  - the alert relay and its host;
  - the remote lock;
  - every real person's profile and every registry row.

  At most, the template would add a short optional-pattern note recording the two alert lessons in §3.

---

## 6. What Would Reopen It

A report from the relaying fork, after at least a few weeks of use by a second person, that says:

- whether introductions and registry rows behaved as designed;
- whether any profile ever loosened a rule;
- how the approver question in §4 played out.

A report of the same kind from any other fork that builds from this blueprint counts equally.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-11-02 | Initial version, recorded with the deferral. |
