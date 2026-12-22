# Privacy Check Setup

Version 1.2 | 2026-12-22 | Production

---

## Document Purpose

How to set up the git metadata privacy check, step by step: once per owner, once per machine, once per repository on GitHub, and when bringing it to a fork. It is written for a person and a session doing the setup together. The person does every step that touches the key or the term list's values; the session explains, checks the results and commits. It never sees the values, and never asks for the key.

What the check enforces, and why, is in `ROUTING.md` (Hard Constraints on git metadata and on the template) and `knowledge/flow/git-collaboration.md` §7. This file is only the how.

> **Routing check:** Load this file when setting up or maintaining the privacy check, or when an upstream sync brings it into a fork for the first time (§5).

> **Edit guard:** Changes to this file are system-layer work. Route to `projects/system/` and record the change in `session-log.md` before editing.

---

## Index

1. [The Pieces](#1-the-pieces)
2. [Once Per Owner: Key and Term List](#2-once-per-owner-key-and-term-list)
3. [Once Per Machine](#3-once-per-machine)
4. [Once Per Repository on GitHub](#4-once-per-repository-on-github)
5. [Bringing the Check to a Fork](#5-bringing-the-check-to-a-fork)
6. [Keeping the List Current](#6-keeping-the-list-current)
7. [In the Template Only](#7-in-the-template-only)
8. [Version History](#version-history)

---

## 1. The Pieces

| Piece | What it is | Where it lives |
|---|---|---|
| Shape patterns | Email addresses, phone and CPR numbers, IBANs in commit messages, branch and tag names, pull request text | In the scripts; nothing to set up |
| The key | 32 random bytes, as base64 | The owner's password manager; `git config --global privacy.hmacKey` on each machine; `PRIVACY_HMAC_KEY` in cloud environments and as a repository secret. Never in a repository |
| The term list | Keyed hashes and short labels of the owner's names, addresses, numbers and dates | One file per machine outside every repository, named by `git config --global privacy.listPath`; `PRIVACY_TERMS` in cloud environments and as a repository secret. Its plain values stay in the password manager only |
| The checks | `scripts/privacy-check.ps1` on git metadata, in every repository; `scripts/template-content-check.ps1` on file content, in the template only | Run by the git hooks, `scripts/commit-push.ps1` and the GitHub Action `.github/workflows/privacy-check.yml` |
| The repository setup | `scripts/privacy-repo-setup.ps1`: each repository's two secrets and branch setting in one command | Run from the owner's machine, after creating a repository and after every list change (§4) |
| The cloud setup | `scripts/cloud-environment-setup.sh`: PowerShell, and the hooks turned on in every repository a cloud session clones | Pasted into the cloud environment's settings as its setup script (§3) |

Without a term list, only the shapes are checked and no key is needed anywhere. A list committed in a repository as `.privacy/denylist.csv` still works, but its labels and size are readable by anyone who can read the repository, so the setup below keeps it outside.

---

## 2. Once Per Owner: Key and Term List

1. **Create the key**, unless one exists. In PowerShell, this copies a new key to the clipboard without showing it: `$b = New-Object byte[] 32; (New-Object Security.Cryptography.RNGCryptoServiceProvider).GetBytes($b); [Convert]::ToBase64String($b) | Set-Clipboard; Remove-Variable b`. Paste it into the password manager as a new entry, then clear the clipboard and any clipboard history.
2. **Write the term list in the password manager**, as a secure note, one entry per line: `value — label — scope`. The separators may be an em dash, an en dash or `--`, with spaces around them.
   - **Values** are anything personal: full names, addresses as street with number and as postcode with town, email addresses, phone numbers, account and ID numbers, dates of birth, employers, other people's names. A value of more than four words is caught only in part, so split long addresses. Leave out common words and one-word names that would block ordinary text. A date needs one line, written year first (YYYY-MM-DD) or day first: it is then also caught with dots, slashes or dashes, with the month written out in Danish or English, and as digits without separators: DDMMYYYY, YYYYMMDD, and DDMMYY with a two-digit year, which is also how a date of birth begins a CPR number.
   - **Labels** are stored, printed and logged, so make them opaque or coarse: `person-03`, `date-02`, `contact-05`, never "spouse date of birth". The import strips notes in brackets or parentheses and any word taken from the value, but relationship words survive.
   - **Scope** is `message` for anything personal. `template` is for a term that is fine in its own fork but must never appear in the template, such as a fork's name. `message+files` marks a term for a fork file check that does not exist yet, and otherwise acts as `message`.
   - Lines that do not fit the layout, such as headings, notes and placeholders starting with `[ADD]`, are skipped.
3. **Never paste the list into a chat, and never save it to a file.** It goes from the password manager to the clipboard, and from there into the import, which clears the clipboard.
4. **Enrol it** on the owner's own machine, after §3 steps 1 and 2. Copy the whole note, then run `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-enrol.ps1 -FromClipboard` from any clone of the template or a fork.
   - It shows the key's `fingerprint-v1` first; stop if that is not the one kept with the key.
   - It then shows every label with its count, and skipped lines by number only. Nothing is written until you type `yes`.
   - Afterwards, clear the clipboard history too, if Windows keeps one (Win+V).
5. **Check it:** `scripts/privacy-enrol.ps1 -Test` takes a line at a hidden prompt and reports what the check would catch in it, without writing anything.

---

## 3. Once Per Machine

`Architecture.md` §6, "Setting up a new machine", has the full list. For the privacy check:

1. **The key:** enter it at a hidden prompt so it never reaches the screen or the shell history: `$s = Read-Host 'Key' -AsSecureString; git config --global privacy.hmacKey ([Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))); Remove-Variable s`.
2. **The list file:** pick a place outside every repository, such as `.privacy\denylist.csv` in the user folder, and run `git config --global privacy.listPath "<path>"`. On the owner's first machine, §2 creates the file there. On any other machine, copy the file over, since it holds only hashes and labels, or enrol the note again.
3. **Check:** `scripts/privacy-check.ps1 -Fingerprint` must print the fingerprint kept with the key.
4. **A cloud environment** takes environment variables instead. `PRIVACY_HMAC_KEY` is the key. `PRIVACY_TERMS` is the list's rows; if the settings field takes a single line, use the rows joined by `;`: `(Get-Content "<path>" | Select-Object -Skip 1) -join ';'`. Its setup script is `scripts/cloud-environment-setup.sh`, pasted into the same settings under Setup script: it installs PowerShell and turns the hooks on in every repository a session clones. A session that starts above several repositories runs none of their own session-start hooks, so without it their hooks stay off. Type the values into the settings directly; never paste the settings into a chat to have them edited, since they hold the key (§6).

---

## 4. Once Per Repository on GitHub

The GitHub Action needs two repository secrets, and the owner's branch setting belongs with them. One command sets all three, from the machine that holds the key and the list, so nothing is ever pasted:

`powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-repo-setup.ps1 -Repo <owner>/<repo>`

- **`-All`** does every repository the signed-in account owns, archived ones excepted; `-Owner <name>` lists another account or organization instead. `-DryRun` shows what it would do and changes nothing.
- **What it sets:** `PRIVACY_HMAC_KEY` from `git config privacy.hmacKey`, `PRIVACY_TERMS` from the file named by `privacy.listPath`, and "Automatically delete head branches" (`-NoAutoDelete` leaves that alone). Both values reach the GitHub CLI on standard input, never on a command line, and the output names repositories, counts and the key's `fingerprint-v1` only.
- **What it refuses**, before changing anything: a list with malformed rows, a list over GitHub's 48 KB limit for a secret, and a list without a key, since the Action would then fail on every push.
- **Run it again whenever a repository is created.** A repository created after the last run has neither secret, and once there are terms its Action fails. Run it again after every change to the list, too (§6).

It needs the GitHub CLI, signed in with access to the repositories' settings (`gh auth login`). By hand, the same two secrets are `git config --global privacy.hmacKey | gh secret set PRIVACY_HMAC_KEY --repo <owner>/<repo>` and `Get-Content "<list path>" -Raw | gh secret set PRIVACY_TERMS --repo <owner>/<repo>`.

**Check:** the next push's Action run prints `fingerprint-v1` in its first step, and it must match. Without the secrets, a repository with no terms passes, and one with terms fails, as intended.

---

## 5. Bringing the Check to a Fork

Run this after the fork's upstream sync (`knowledge/flow/upstream-sync.md`) has brought in the scripts, the hooks, `.github/workflows/privacy-check.yml` and `CLAUDE.md`. Work through it in order, one step at a time.

**A fork whose last sync predates the check** meets three things in that sync:

- **`.gitattributes` is usually hand-fitted** (`upstream-sync.md` §3), and the hooks need its two LF lines, `*.sh text eol=lf` and `.githooks/* text eol=lf`. Take those. The template's `* text=auto` also renormalizes every text file the fork committed with CRLF, so take it only once `git add --renormalize .` in a scratch clone has shown what would change.
- **`scripts/sync-check.ps1` reads the push authorization from `.branch-authorization`** (`Architecture.md` §6 step 11). A fork that records it elsewhere, such as in its own `ROUTING.md`, is told that no authorization exists. Create the file first, or keep the fork's own script and add only the new identity notice.
- **Bring `.githooks/commit-msg` last.** It checks the very next commit, so it refuses commits until the fork's new rules, its identity and the scripts the hook calls are all in place.

1. **`TEMPLATE.md` must not exist in the fork.** A sync never brings it, but if one is there, from the fork's creation, delete it: it would apply the template's no-personal-content rule to the fork.
2. **The hooks are active:** `git config core.hooksPath` prints `.githooks` (`Architecture.md` §6 step 10).
3. **No committed list.** If the fork has a `.privacy/denylist.csv` with rows, append its data rows to the owner's list file (same key, same hashes), then delete the rows from the fork and commit.
4. **The secrets** are set for the fork (§4).
5. **Calibrate the shapes on the fork's own history**, since a fork's messages differ from the template's: `& ./scripts/privacy-check.ps1 -Commits (git rev-list HEAD)`. It names only the kind of match and where. Old history is never re-checked by the hooks, so this only shows how often the shapes would fire, to judge whether they fit this fork. Report the counts to the owner, not the commits.
6. **First push:** the Action runs; check the fingerprint and that it passes.

The owner's one list outside every repository covers every fork; nothing is enrolled per fork.

---

## 6. Keeping the List Current

- **Adding terms:** run the import again with the updated note; terms already on the list are skipped. Single values can be added at the hidden prompt by running `scripts/privacy-enrol.ps1` without switches.
- **Removing a label's terms:** `scripts/privacy-enrol.ps1 -RemoveLabel <label>`.
- **After any change,** copy the list file to the owner's other machines, run `scripts/privacy-repo-setup.ps1 -All` (§4), and update the cloud environments. Until then, those places check against the old list.
- **A new key** means enrolling the whole list again, since every hash depends on the key, and updating the key in every place in §3 and §4; §4's script does every repository at once.
- **A key that has been shown anywhere** — in a chat, a log, a screenshot or a shared screen — is replaced at once, as above. Check the fingerprint everywhere afterwards: on each machine, in a new cloud session, and in the next Action run of each repository. A session started before the change keeps the old values until it is restarted.

---

## 7. In the Template Only

While `TEMPLATE.md` exists, `scripts/template-content-check.ps1` also checks the lines every commit adds to files, against every term on the list. The owner's own name may stay on the list: the check exempts only the owner's copyright and credit lines in `LICENSE` and `README.md` (`ROUTING.md`, the template rule's one exception).

- **Once the list is first in place,** scan everything already in the template: `& ./scripts/template-content-check.ps1 -All`. It reports file, line and label only. Make each hit general (`ROUTING.md`'s template rule) or, for Version History rows and session-log turns, which must not be edited, raise it with the owner.
- **To keep fork names out of the template,** enrol them with the scope `template` (§2). The template then refuses them in files and in git metadata, and every fork can still name itself in its own commits.

---

## Version History

| Version | Date | Summary |
|---|---|---|
| 1.0 | 2026-10-20 | Initial version. |
| 1.1 | 2026-10-28 | §5: `.gitattributes` is a tracked path, hand-fitted, rather than one a sync never brings. |
| 1.2 | 2026-12-22 | §7: the owner's name may stay on the term list; the owner's credit lines are exempt. |
