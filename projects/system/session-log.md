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
