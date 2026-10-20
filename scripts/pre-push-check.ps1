[CmdletBinding()]
param()

# Invoked by .githooks/pre-push (requires `git config core.hooksPath
# .githooks` -- see Architecture.md section 6). Blocks a push that creates or
# updates a branch other than this repo's default branch -- operationalizes
# the ROUTING.md Hard Constraint "work directly on the default branch by
# default" mechanically, the same way pre-commit-check.ps1 already does
# for the system-layer-logging and secret-pattern constraints, instead of
# relying solely on the model remembering it.
#
# A branch deletion is never blocked -- cleanup is always fine, only
# creating/updating content on a non-default branch is checked. Tag
# pushes are out of scope for the branch check.
#
# Also the backstop for scripts/commit-metadata-check.ps1: every commit being
# pushed that is not already on a remote, and every branch and tag name, is
# checked for AI attribution, AI mentions and personal identities. The
# commit-msg hook checks each commit as it is made, but only where the hooks
# were active -- a commit made before core.hooksPath was set in a fresh
# clone, or with --no-verify, never met it.
#
# The same commits and names also go through scripts/privacy-check.ps1, for
# personal and sensitive information, for the same reason. In the template
# repository, scripts/template-content-check.ps1 also checks the lines those
# commits add to files. All checks always run, so one push attempt reports every
# problem at once.
#
# Honest limitation: this only fires when a session drives `git push`
# itself. It cannot catch a branch a session-launch environment assigned
# before any local git command ran, or a push made through a platform API
# rather than local git -- see ROUTING.md's Hard Constraint for what to do
# if you find yourself already on a non-default branch you didn't choose.
#
# A fork using a different default branch name than "main" should change
# $defaultBranch below -- this is a template default, not derived
# automatically, to keep the check simple and dependency-free.

$defaultBranch = "main"

# Locate git rather than assuming it is on PATH: PATH first (Linux, and any normal Git
# for Windows install), then GitHub Desktop's bundled copy, which on some Windows
# machines is the only git present. See scripts/validate.ps1 for the full rationale.
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $gitExe) {
    Write-Host "pre-push: no git executable found, skipping check" -ForegroundColor Yellow
    exit 0
}

$repoRoot = (& $gitExe rev-parse --show-toplevel 2>$null)
if (-not $repoRoot) {
    Write-Host "pre-push: could not determine repo root, skipping check" -ForegroundColor Yellow
    exit 0
}

$stdinText = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($stdinText)) {
    exit 0
}

$blockedBranches = @()
$pushedRefNames = @()
$newCommits = @()
foreach ($line in ($stdinText -split "`r?`n")) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $parts = $line -split '\s+'
    if ($parts.Count -lt 4) { continue }
    $localOid = $parts[1]
    $remoteRef = $parts[2]

    # Deletions (local side is all-zeros) are never blocked.
    if ($localOid -match '^0+$') { continue }

    # Metadata check targets: every ref name, branch or tag, and only the
    # commits no remote already has -- history that is already pushed is
    # never re-checked.
    $pushedRefNames += ($remoteRef -replace '^refs/(heads|tags)/', '')
    $newCommits += @(& $gitExe -C $repoRoot rev-list $localOid --not --remotes 2>$null)

    # Tags aren't branches -- not in scope for the branch check.
    if ($remoteRef -notmatch '^refs/heads/') { continue }

    $branchName = $remoteRef -replace '^refs/heads/', ''
    if ($branchName -ne $defaultBranch) {
        $blockedBranches += $branchName
    }
}

$newCommits = @($newCommits | Where-Object { $_ } | Select-Object -Unique)
& (Join-Path $PSScriptRoot "commit-metadata-check.ps1") -Commits $newCommits -RefNames $pushedRefNames
$metadataBlocked = ($LASTEXITCODE -ne 0)
& (Join-Path $PSScriptRoot "privacy-check.ps1") -Commits $newCommits -RefNames $pushedRefNames
$privacyBlocked = ($LASTEXITCODE -ne 0)
# In the template repository only: the lines those commits add to files.
& (Join-Path $PSScriptRoot "template-content-check.ps1") -Commits $newCommits
$contentBlocked = ($LASTEXITCODE -ne 0)

if ($blockedBranches.Count -eq 0) {
    if ($metadataBlocked -or $privacyBlocked -or $contentBlocked) { exit 1 }
    exit 0
}

Write-Host ""
Write-Host "PUSH BLOCKED: pushing to a non-default branch" -ForegroundColor Red
Write-Host ""
foreach ($b in $blockedBranches) {
    Write-Host "  - $b (default branch is '$defaultBranch')" -ForegroundColor Red
}
Write-Host ""
Write-Host "ROUTING.md Hard Constraints: work directly on '$defaultBranch' by default." -ForegroundColor Yellow
Write-Host "Branching is fine when the human explicitly asked for one, or there is a" -ForegroundColor Yellow
Write-Host "specific, stated reason for needing isolation -- state the reason, then use" -ForegroundColor Yellow
Write-Host "'git push --no-verify' deliberately. That bypass is visible in the push" -ForegroundColor Yellow
Write-Host "process, not silent." -ForegroundColor Yellow
Write-Host ""
exit 1
