# privacy-action.ps1
# Runs the git metadata checks inside GitHub Actions, for
# .github/workflows/privacy-check.yml: scripts/commit-metadata-check.ps1 (AI tools
# and identity) and scripts/privacy-check.ps1 (personal and sensitive information),
# over the pushed commits and branch or tag name, or over a pull request's commits,
# branch name, title and description.
#
# Every input comes from an environment variable the workflow sets, never from the
# command line or from text pasted into the workflow's script. Branch names and pull
# request text are untrusted input, and interpolating them into a script is the
# classic workflow injection hole. Here they are only ever data.
#
#   EVENT_NAME      push or pull_request
#   DEFAULT_BRANCH  the repository's default branch
#   REPO_PRIVATE    "true" for a private repository. Anything else -- public, or
#                   unknown -- hides term labels, because then anyone can read the
#                   run's log.
#   push:           REF_NAME, BEFORE, AFTER, DELETED
#   pull_request:   BASE_SHA, HEAD_SHA, HEAD_REF, PR_TITLE, PR_BODY
#
# Which commits: a push checks BEFORE..AFTER. For a new branch or tag, or when the
# runner does not have BEFORE (a rewritten history), it checks every commit not on
# the default branch, and for the default branch itself at least AFTER. A pull
# request checks BASE_SHA..HEAD_SHA. Commits already on the default branch are never
# re-checked, the same rule as the local pre-push hook.
#
# Detection only: by the time this runs, a push has landed. A failure shows as a
# failed run and GitHub's usual notification.
#
# Exit 0 = clean. Exit 1 = at least one check failed.

$ErrorActionPreference = 'Continue'
$repoRoot = Split-Path $PSScriptRoot -Parent
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    Write-Host "privacy-action: no git executable found -- the checks did NOT run." -ForegroundColor Red
    exit 1
}

function Test-Commit([string]$Sha) {
    if (-not $Sha -or $Sha -match '^0+$') { return $false }
    & $gitExe -C $repoRoot cat-file -e "$Sha^{commit}" 2>$null
    return ($LASTEXITCODE -eq 0)
}

$commits = @()
$refNames = @()
$prText = $null
$default = $env:DEFAULT_BRANCH
if (-not $default) { $default = 'main' }

if ($env:EVENT_NAME -eq 'push') {
    if ($env:DELETED -eq 'true') {
        Write-Host "A deleted branch or tag: nothing to check."
        exit 0
    }
    $refNames = @($env:REF_NAME)
    $after = $env:AFTER
    if (Test-Commit $env:BEFORE) {
        $commits = @(& $gitExe -C $repoRoot rev-list "$($env:BEFORE)..$after" 2>$null)
    } else {
        $commits = @(& $gitExe -C $repoRoot rev-list $after --not "refs/remotes/origin/$default" 2>$null)
        if ($commits.Count -eq 0 -and (Test-Commit $after)) { $commits = @($after) }
    }
} elseif ($env:EVENT_NAME -eq 'pull_request') {
    $refNames = @($env:HEAD_REF)
    $commits = @(& $gitExe -C $repoRoot rev-list "$($env:BASE_SHA)..$($env:HEAD_SHA)" 2>$null)
    $prText = ([string]$env:PR_TITLE) + "`n`n" + ([string]$env:PR_BODY)
} else {
    Write-Host "Event '$($env:EVENT_NAME)' is not a push or a pull request: nothing to check."
    exit 0
}
$commits = @($commits | Where-Object { $_ } | Select-Object -Unique)
$refNames = @($refNames | Where-Object { $_ })
$hideLabels = ($env:REPO_PRIVATE -ne 'true')
if ($hideLabels) { Write-Host "Not known to be a private repository: listed terms are reported without their labels." }

Write-Host "Checking $($commits.Count) commit(s) and $($refNames.Count) branch or tag name(s)."
& (Join-Path $PSScriptRoot 'commit-metadata-check.ps1') -Commits $commits -RefNames $refNames
$metadataStatus = $LASTEXITCODE
& (Join-Path $PSScriptRoot 'privacy-check.ps1') -Commits $commits -RefNames $refNames -RequireKey -HideLabels:$hideLabels
$privacyStatus = $LASTEXITCODE
# In the template repository only: the lines these commits add to files.
& (Join-Path $PSScriptRoot 'template-content-check.ps1') -Commits $commits -RequireKey -HideLabels:$hideLabels
$contentStatus = $LASTEXITCODE

$prMetadataStatus = 0
$prPrivacyStatus = 0
if ($null -ne $prText) {
    # Passed with -Message, which is checked verbatim. -MessageFile would drop lines
    # starting with '#' as git comments, and in a pull request description those are
    # markdown headings. Findings are reported as "message line N": line 1 is the
    # title, the description starts at line 3.
    Write-Host ""
    Write-Host "Checking the pull request title and description (line 1 is the title)."
    & (Join-Path $PSScriptRoot 'commit-metadata-check.ps1') -Message $prText
    $prMetadataStatus = $LASTEXITCODE
    & (Join-Path $PSScriptRoot 'privacy-check.ps1') -Message $prText -RequireKey -HideLabels:$hideLabels
    $prPrivacyStatus = $LASTEXITCODE
}

if ($metadataStatus -ne 0 -or $privacyStatus -ne 0 -or $contentStatus -ne 0 -or $prMetadataStatus -ne 0 -or $prPrivacyStatus -ne 0) {
    exit 1
}
Write-Host "All checks passed."
exit 0
