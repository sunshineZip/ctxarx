#!/bin/bash
# cloud-environment-setup.sh
# Setup script for a cloud environment whose sessions clone repositories from this
# template or a fork of it, such as a Claude Code cloud environment. It is not run
# from the repository: paste it into the environment's settings under Setup script,
# and every new session's container runs it (Architecture.md section 6, "Setting up
# a new machine"; knowledge/flow/privacy-setup.md section 3).
#
# It does two things the repositories' own session-start hooks cannot always do:
#   - installs PowerShell, which the git hooks and the privacy checks need, from
#     Microsoft's package repository for the container's Ubuntu release, through
#     the environment's proxy CA bundle when there is one;
#   - turns on the tracked hooks (git config core.hooksPath .githooks) in every
#     repository under the root folder that has a .githooks folder. A session that
#     starts above several repositories runs none of their session-start hooks,
#     so without this their hooks stay off.
#
# It never fails the environment's start. A failed install is reported, and the
# hooks are then left off, since hooks that cannot run would refuse every commit.
#
# The environment's settings also hold, beside this script and never in a tracked
# file: GIT_AUTHOR_NAME, GIT_AUTHOR_EMAIL, GIT_COMMITTER_NAME and GIT_COMMITTER_EMAIL
# (a GitHub username and its noreply address), and PRIVACY_HMAC_KEY and
# PRIVACY_TERMS if the owner keeps a term list. SETUP_REPO_ROOT overrides the root
# folder, /home/user by default.
ROOT="${SETUP_REPO_ROOT:-/home/user}"
if ! command -v pwsh >/dev/null 2>&1; then
  V="$(. /etc/os-release 2>/dev/null && echo "$VERSION_ID")"; V="${V:-24.04}"
  CA=(); [ -f /root/.ccr/ca-bundle.crt ] && CA=(--cacert /root/.ccr/ca-bundle.crt)
  export DEBIAN_FRONTEND=noninteractive
  { curl -sS -L "${CA[@]}" -o /tmp/packages-microsoft-prod.deb \
      "https://packages.microsoft.com/config/ubuntu/${V}/packages-microsoft-prod.deb" &&
    dpkg -i /tmp/packages-microsoft-prod.deb >/dev/null &&
    apt-get update -qq >/dev/null &&
    apt-get install -y -qq powershell >/dev/null; } || echo "setup: PowerShell install failed; git hooks left inactive." >&2
  rm -f /tmp/packages-microsoft-prod.deb
fi
if command -v pwsh >/dev/null 2>&1; then
  for hooks in "$ROOT"/*/.githooks; do
    [ -d "$hooks" ] || continue
    repo="$(dirname "$hooks")"
    git -C "$repo" rev-parse --git-dir >/dev/null 2>&1 || continue
    git -C "$repo" config core.hooksPath .githooks && echo "setup: git hooks active in $(basename "$repo")"
  done
fi
exit 0
