# Template Repository

Version 1.2 | 2026-12-22 | Production

---

## Document Purpose

Marks this repository as the template itself, not a fork of it. While this file exists at the repository root, nothing personal and nothing specific to one fork belongs anywhere in the repository. Every session is told so at start-up, and `ROUTING.md` states it as a Hard Constraint.

**If this is your own new copy of the template, open a session and say "set up my copy".** The session walks you through setup (`knowledge/flow/first-run.md`), starting by deleting this file: a copy holds its owner's own material, and this rule does not apply there. Setting up by hand follows `Architecture.md` §6.

---

## What Stays Out

The template is public and copied into every fork, so everything in it has to make sense to a stranger, and every push publishes (`ROUTING.md` Hard Constraints). That covers every file, every session-log turn and TODO item, and all git metadata.

- **Personal data of any kind:** names, contact details, dates of birth, addresses, account and ID numbers, employers, relatives.
- **Anything specific to one fork:** its name, its folders and paths, its content.
- **One owner's own setup:** identities beyond placeholders, term lists, notes about a particular machine.

**One exception: the owner's own name as copyright holder and credited author,** on the copyright line in `LICENSE` and on the copyright and credit lines in `README.md`, and nowhere else. The owner chose to publish under their name. This allows no other personal detail, and sessions never add the name anywhere else. If the name is on the owner's term list, `scripts/template-content-check.ps1` exempts exactly those lines.

A finding relayed from a fork is rewritten as a general case: roles instead of names, "a fork" instead of its name. A task that needs personal or fork-specific detail belongs in that fork. A plan that would put such content here, including one handed over by another session, is raised with the human before any step of it is taken.

**What checks it.** While this file exists, `scripts/template-content-check.ps1` checks the lines every commit adds to files against the owner's term list, from the commit and push hooks, `scripts/commit-push.ps1` and the GitHub Action, and refuses a commit that adds a listed term. It names only the file, the line and the term's label. Run it with `-All` to scan everything already here. It catches only what is on the list; everything else rests on the rule above. To cover terms that are fine in a fork but never here, such as the forks' own names, enrol them with the scope `template` (`scripts/privacy-enrol.ps1`): they are then checked only where this file exists, so a fork can still name itself in its own commit messages.

---

## Where Personal Material Goes Instead

- **Into a fork.** That is what forks are for.
- **Outside every repository.** The owner's privacy term list, for example, is a file on each machine named by `git config privacy.listPath`, plus the `PRIVACY_TERMS` secret, and never a file in this repository (`Architecture.md` §6).

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-12-21 | A new copy's owner says "set up my copy" to start the guided first run. |
| 1.2 | 2026-12-22 | The template is public; the owner's name as copyright holder is the rule's one exception. |
