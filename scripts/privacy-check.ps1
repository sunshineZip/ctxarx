[CmdletBinding()]
param(
    [string]$MessageFile,
    [string]$Message,
    [string[]]$Commits = @(),
    [string[]]$RefNames = @(),
    [switch]$RequireKey,
    [switch]$Fingerprint,
    [switch]$HideLabels
)

# Checks git metadata -- commit messages, branch and tag names -- for personal or
# sensitive information, under ROUTING.md's Hard Constraint that git metadata
# carries none. Author and committer identity is a separate rule, checked by
# scripts/commit-metadata-check.ps1, and is not repeated here.
#
# Two layers, both in scripts/privacy-lib.ps1:
#   A. Shape patterns: email addresses, phone numbers (Danish and international),
#      Danish CPR numbers, IBANs. They describe formats, not people, so they are
#      safe to keep in the repo, and they catch values nobody has listed.
#   B. A keyed, hashed term list: names, addresses, numbers and dates enrolled with
#      scripts/privacy-enrol.ps1. Only HMAC-SHA256 hashes and neutral labels are
#      stored. The list can live in three places, all combined (privacy-lib.ps1,
#      Read-PrivacyTermSources): outside every repository in a file named by git
#      config privacy.listPath, the recommended place; in the environment variable
#      PRIVACY_TERMS, for GitHub Actions and cloud sessions; or committed in the
#      repository as .privacy/denylist.csv, where its labels and size are readable by
#      anyone who can read the repository. The key is read from the environment
#      variable PRIVACY_HMAC_KEY, else from git config privacy.hmacKey, as base64,
#      and is never stored in a repository. A plain hash of a name or a date of birth
#      could be reversed by brute force in seconds; a keyed one cannot.
#
# Output never repeats the matched text -- only the shape, or the term's label, and
# where it was found. It lands in terminals, session transcripts and Actions logs.
# -HideLabels reports a listed term without its label, for places anyone can read,
# such as a public repository's Actions logs.
#
# No override. A shape that matches something harmless (a Unix timestamp, an IP
# address, a plain 8-digit number) is reworded like any other hit. Skipping the
# hooks with --no-verify needs the human's explicit decision for that commit.
#
# Missing or unreadable key: a key is needed only when the list has entries. Then a
# local run warns that the list was not checked and still checks the shapes, and
# with -RequireKey, or under GitHub Actions, the run fails. An empty or missing list
# needs no key anywhere, so a repository that has enrolled nothing -- the template
# itself, or a fresh fork -- passes without the secret.
#
# A list committed in a repository belongs to that repository: the template ships
# an empty one and never syncs a list to forks (knowledge/flow/upstream-sync.md
# section 3).
#
# -Fingerprint prints fingerprint-v1 of the key and exits, so every place the key
# lives can be compared without revealing it.
#
# Exit 0 = clean, or a fingerprint printed. Exit 1 = blocked, or no usable key
# where one is required.
#
# Tested by scripts/privacy-check-test.ps1, with invented values only.

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'privacy-lib.ps1')

$requireKey = $RequireKey -or ($env:GITHUB_ACTIONS -eq 'true')

# --- Locate git rather than assuming it is on PATH -- same order as the other
#     scripts; see scripts/validate.ps1 for the full rationale. ---
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $gitExe) {
    Write-Host "privacy-check: no git executable found -- the privacy check did NOT run." -ForegroundColor Yellow
    if ($requireKey) { exit 1 }
    exit 0
}

# This script lives in scripts/, so the repo root is one level up -- independent of
# the caller's working directory.
$repoRoot = Split-Path $PSScriptRoot -Parent
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if ($Fingerprint) {
    $key = Get-PrivacyKey $gitExe $repoRoot
    if ($null -eq $key.Bytes) {
        Write-Host "privacy-check: $($key.Problem) -- no fingerprint." -ForegroundColor Yellow
        exit 1
    }
    Write-Output ("fingerprint-v1: " + (Get-PrivacyFingerprint $key.Bytes))
    exit 0
}

$list = Read-PrivacyTermSources $gitExe $repoRoot
foreach ($source in $list.Sources) {
    if ($source.Missing) {
        Write-Host "privacy-check: git config $($source.Name) names a file that does not exist -- those terms were NOT checked." -ForegroundColor Yellow
    }
    if ($source.Malformed -gt 0) {
        Write-Host "privacy-check: $($source.Malformed) malformed row(s) in $($source.Name) were ignored (not shown)." -ForegroundColor Yellow
    }
}

$hmac = $null
$keyProblem = $null
if ($list.Map.Count -gt 0) {
    $key = Get-PrivacyKey $gitExe $repoRoot
    if ($null -ne $key.Bytes) { $hmac = New-PrivacyHmac $key.Bytes } else { $keyProblem = $key.Problem }
}

$findings = New-Object System.Collections.Generic.List[object]
$seen = New-Object 'System.Collections.Generic.HashSet[string]'

function Add-Finding([string]$Kind, [string]$Where, [string]$Label) {
    if ($HideLabels -and $Kind -eq 'term') { $Label = 'a listed term' }
    if ($seen.Add("$Kind|$Where|$Label")) {
        $findings.Add([PSCustomObject]@{ Kind = $Kind; Where = $Where; Label = $Label })
    }
}

# Checks text line by line. $Where names the source; line numbers are added unless
# the source is a single name.
#
# Fails closed: an internal error on one line becomes a blocking finding for that
# line, and the remaining lines are still checked. Only the error's type and script
# line are shown -- PowerShell's own error text can quote the value being processed.
function Test-Text([string]$Text, [string]$Where, [switch]$NoLineNumbers) {
    $lines = $Text -split "`r?`n"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if (-not $line.Trim()) { continue }
        if ($NoLineNumbers) { $loc = $Where } else { $loc = "$Where line $($i + 1)" }
        try {
            foreach ($label in (Get-PrivacyShapeLabels $line)) { Add-Finding 'shape' $loc $label }
            if ($null -ne $hmac) {
                foreach ($label in (Get-PrivacyTermLabels $hmac $list.Map $line)) { Add-Finding 'term' $loc $label }
            }
        } catch {
            $detail = $_.Exception.GetType().Name + ' at ' + [System.IO.Path]::GetFileName($_.InvocationInfo.ScriptName) + ':' + $_.InvocationInfo.ScriptLineNumber
            Add-Finding 'error' $loc "the check failed here ($detail), so this line is not cleared"
        }
    }
}

$tmp = [System.IO.Path]::GetTempFileName()
try {
    # --- The message about to be committed (commit-msg hook). Comment lines and
    #     anything below a scissors line are removed first, exactly as
    #     scripts/commit-metadata-check.ps1 does: git strips them before storing an
    #     edited message. ---
    if ($MessageFile) {
        $resolved = (Resolve-Path -LiteralPath $MessageFile -ErrorAction SilentlyContinue)
        if (-not $resolved) {
            Write-Host "privacy-check: message file '$MessageFile' not found -- check did NOT run." -ForegroundColor Yellow
            if ($requireKey) { exit 1 }
            exit 0
        }
        $raw = [System.IO.File]::ReadAllText($resolved.ProviderPath, [System.Text.Encoding]::UTF8)
        $commentChar = (& $gitExe -C $repoRoot config --get core.commentChar 2>$null)
        if (-not $commentChar -or $commentChar -eq 'auto') { $commentChar = '#' }
        $scissors = '^' + [regex]::Escape($commentChar) + ' -+ >8 -+\s*$'
        $kept = New-Object System.Collections.Generic.List[string]
        foreach ($line in ($raw -split "`r?`n")) {
            if ($line -match $scissors) { break }
            if ($line.StartsWith($commentChar)) { continue }
            $kept.Add($line)
        }
        Test-Text ($kept -join "`n") 'message'
    }

    # --- A message passed directly (commit-push.ps1, before it commits). ---
    if ($Message) {
        Test-Text $Message 'message'
    }

    # --- Commits about to be pushed. git writes the stored message to a file itself,
    #     so it arrives as UTF-8 regardless of the console's code page. ---
    foreach ($sha in $Commits) {
        if (-not $sha) { continue }
        $short = (& $gitExe -C $repoRoot rev-parse --short $sha 2>$null)
        & $gitExe -C $repoRoot log -1 --format=%B "--output=$tmp" $sha 2>$null
        $text = [System.IO.File]::ReadAllText($tmp, [System.Text.Encoding]::UTF8)
        Test-Text $text "commit $short"
    }

    # --- Branch and tag names. The name itself is not printed: it may be the leak. ---
    foreach ($ref in $RefNames) {
        if ($ref) { Test-Text $ref 'branch or tag name' -NoLineNumbers }
    }
} finally {
    Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
}

if ($keyProblem -and -not $requireKey -and $list.Map.Count -gt 0) {
    Write-Host "privacy-check: $keyProblem -- the hashed term list was NOT checked; the shape patterns were." -ForegroundColor Yellow
    Write-Host "  The key is base64, kept outside the repo: PRIVACY_HMAC_KEY, or git config privacy.hmacKey." -ForegroundColor Yellow
}

$keyFailure = ($requireKey -and $keyProblem)
if ($findings.Count -eq 0 -and -not $keyFailure) {
    exit 0
}

Write-Host ""
if ($findings.Count -gt 0) {
    Write-Host "BLOCKED: git metadata contains personal or sensitive information" -ForegroundColor Red
    Write-Host ""
    foreach ($f in $findings) {
        $tag = ("[" + $f.Kind + "]").PadRight(8)
        Write-Host "  $tag $($f.Where) -- $($f.Label)" -ForegroundColor Red
    }
    Write-Host ""
    Write-Host "Nothing above repeats the matched text. [shape] is a format such as a phone" -ForegroundColor Yellow
    Write-Host "number; [term] is an entry on the owner's hashed term list, shown by its label" -ForegroundColor Yellow
    Write-Host "(or only as 'a listed term' where the output is public)." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "ROUTING.md Hard Constraints: metadata says what kind of change was made and" -ForegroundColor Yellow
    Write-Host "where, never who it concerns or which facts it records. Refer to people by" -ForegroundColor Yellow
    Write-Host "role, use neutral project labels, and leave out contact details, ID and" -ForegroundColor Yellow
    Write-Host "account numbers, dates of birth and amounts (knowledge/flow/git-collaboration.md" -ForegroundColor Yellow
    Write-Host "section 7)." -ForegroundColor Yellow
    if (@($findings | Where-Object { $_.Kind -eq 'shape' }).Count -gt 0) {
        Write-Host ""
        Write-Host "A [shape] can also be something harmless with the same format. Reword it the" -ForegroundColor Yellow
        Write-Host "same way: a Unix timestamp as an ISO date, an IP address as the machine's name," -ForegroundColor Yellow
        Write-Host "a plain 8-digit number with thousands separators (23,456,789)." -ForegroundColor Yellow
    }
    Write-Host ""
    Write-Host "There is no override. Reword the message (git commit --amend for the latest" -ForegroundColor Yellow
    Write-Host "commit) or rename the branch (git branch -m). Skipping the hooks with" -ForegroundColor Yellow
    Write-Host "--no-verify needs the human's explicit decision for that commit." -ForegroundColor Yellow
}
if ($keyFailure) {
    if ($findings.Count -gt 0) { Write-Host "" }
    Write-Host "BLOCKED: $keyProblem -- the hashed term list has entries but cannot be checked," -ForegroundColor Red
    Write-Host "and a key is required here. In GitHub Actions, set the repository secret PRIVACY_HMAC_KEY." -ForegroundColor Red
}
Write-Host ""
exit 1
