---
type: domain
domain: example-domain
---

# Example Domain — Description

Version 1.0 | 2026-10-20 | Production

---

## Document Purpose

Scope and load conditions for the Example Domain. Load this file when working on any project that touches [describe what this domain covers — e.g. "the billing subsystem" or "vendor onboarding processes"].

> **Setup note:** This is a template. Replace all bracketed placeholders with real content for your domain, including the `domain:` value in the frontmatter above. Rename the folder from `example-domain/` to a meaningful name. Update ROUTING.md Step 2 and `knowledge/domains/index.md` accordingly.

---

> **Routing check:** Load this file only when directed by ROUTING.md Step 2 or Step 4. Reading it does not authorise you to begin work — complete all four routing steps first.

> **Brevity constraint:** This file loads on every request matched to this domain. Keep it under one page. Its job is to answer two questions: does this domain apply, and which `knowledge.md` sections are likely relevant? Knowledge belongs in `knowledge.md`, not here.

---

## Domain Scope

**This domain covers:**
- [Primary subject area 1 — e.g. "All configuration settings for the billing service"]
- [Primary subject area 2]
- [Primary subject area 3]

**This domain does NOT cover:**
- [Explicitly excluded area 1 — name another domain if there is overlap risk]
- [Explicitly excluded area 2]

**Overlap risk:** If a request could plausibly touch both this domain and [name of adjacent domain], [describe how to decide which domain applies, or state that both should be loaded].

---

## When to Load This Domain

Load this description file and `knowledge.md` when:
- [Trigger condition 1 — e.g. "The request involves changing a billing configuration"]
- [Trigger condition 2]
- [Trigger condition 3]

Do not load this domain when:
- [Exclusion condition 1 — e.g. "The request is about payment processing, which belongs to the Payments domain"]
- [Exclusion condition 2]

---

## Working Constraints

When working in this domain, apply these constraints:

- **[Constraint 1]** — [Explanation. e.g. "Never modify production configuration directly — all changes must go through the staging environment first."]
- **[Constraint 2]** — [Explanation.]
- **[Constraint 3]** — [Explanation.]

---

## Key Contacts and Ownership

| Role | Responsible for | Notes |
|---|---|---|
| [Role or team name] | [What they own in this domain] | [Any relevant notes] |

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
