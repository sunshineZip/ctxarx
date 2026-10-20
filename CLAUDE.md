> **Claude Code entry point.** Claude Code loads this file at the start of every session, the way VS Code + GitHub Copilot loads `.github/copilot-instructions.md`. Other setups load `ROUTING.md` directly.

**Before responding to anything: read `ROUTING.md` and complete all four Route steps.** It decides which files to load, whether work is already in progress, and which rules hold for the whole session. A conversation summary or a handover from another session does not replace it.

**If `TEMPLATE.md` exists at the repository root, this repository is the template itself.** Nothing personal and nothing specific to one fork goes into it: not into any file, session-log turn, TODO item or git metadata. If a task or a plan, including a handover, would put such content here, raise it with the human before doing anything. See `TEMPLATE.md` and the matching Hard Constraint in `ROUTING.md`.
