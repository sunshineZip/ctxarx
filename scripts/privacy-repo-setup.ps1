[CmdletBinding()]
param(
    [string[]]$Repo = @(),
    [switch]$All,
    [string]$Owner = '',
    [switch]$NoAutoDelete,
    [switch]$DryRun,
    [string]$GhExe = 'gh'
)

# privacy-repo-setup.ps1
# One command for the per-repository part of the git metadata privacy check
# (knowledge/flow/privacy-setup.md section 4). For each repository on GitHub it:
#   - sets the Actions secret PRIVACY_HMAC_KEY from this machine's key,
#   - sets the Actions secret PRIVACY_TERMS from this machine's term list,
#   - turns on "Automatically delete head branches" (skip with -NoAutoDelete).
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-repo-setup.ps1 -Repo <owner>/<name>
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-repo-setup.ps1 -All
#
# Run it from the machine that holds the key and the list (git config
# privacy.hmacKey and privacy.listPath), from any clone of the template or a fork.
# Run it again after creating a repository, and after every change to the term
# list, so that every repository checks against the same list. -All covers every
# repository the signed-in account owns, archived ones excepted; -Owner names
# another account or organization. -DryRun shows what it would do and changes
# nothing.
#
# Nothing secret is shown or put on a command line: the key and the list reach the
# GitHub CLI on its standard input. The output names repositories, counts and the
# key's fingerprint-v1 only. Cloud environments are not covered: they take the
# same values as environment variables in their own settings (Architecture.md
# section 6, "Setting up a new machine").
#
# Needs the GitHub CLI, signed in (gh auth login) with access to the repositories'
# settings. -GhExe exists for the self-test, which runs this against a stand-in.
#
# Exit 0 = every repository done, or the dry run listed them. Exit 1 = a problem
# found before anything was changed, or at least one repository failed.

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'privacy-lib.ps1')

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
$repoRoot = Split-Path $PSScriptRoot -Parent

function Stop-Setup([string]$Why) {
    Write-Host "privacy-repo-setup: $Why -- nothing was changed." -ForegroundColor Red
    exit 1
}

if (-not (Get-Command $GhExe -ErrorAction SilentlyContinue)) {
    Stop-Setup "the GitHub CLI ('$GhExe') was not found. Install it, then sign in with: gh auth login"
}

# --- The key: the same lookup the check uses, environment first, then git config. ---
$key = Get-PrivacyKey $gitExe $repoRoot
$keyText = $null
if ($key.Bytes) {
    $keyText = [Convert]::ToBase64String($key.Bytes)
    Write-Host ("Key:        {0}, fingerprint-v1 {1}" -f $key.Source, (Get-PrivacyFingerprint $key.Bytes))
} elseif ($key.Source) {
    Stop-Setup "the key in $($key.Source) is not valid base64 (not shown)"
} else {
    Write-Host "Key:        none on this machine; PRIVACY_HMAC_KEY is left as it is." -ForegroundColor Yellow
}

# --- The term list: the file named by git config privacy.listPath. ---
$listText = $null
$listPath = Get-PrivacyListPath $gitExe $repoRoot
if ($listPath) {
    if (-not (Test-Path -LiteralPath $listPath)) {
        Stop-Setup "git config privacy.listPath names a file that does not exist"
    }
    $read = Read-PrivacyDenylist $listPath
    if ($read.Malformed -gt 0) {
        Stop-Setup "the term list has $($read.Malformed) malformed row(s); rebuild it with scripts/privacy-enrol.ps1"
    }
    $listText = [System.IO.File]::ReadAllText($listPath, [System.Text.Encoding]::UTF8)
    $listBytes = [System.Text.Encoding]::UTF8.GetByteCount($listText)
    if ($listBytes -gt 49152) {
        Stop-Setup "the term list is $listBytes bytes, over GitHub's 48 KB limit for a secret"
    }
    if ($read.Map.Count -gt 0 -and -not $keyText) {
        Stop-Setup "this machine has a term list but no key; the Action would fail on every push"
    }
    Write-Host ("Term list:  {0} entries, {1} bytes (git config privacy.listPath)" -f $read.Map.Count, $listBytes)
} else {
    Write-Host "Term list:  none on this machine; PRIVACY_TERMS is left as it is." -ForegroundColor Yellow
}

if (-not $keyText -and -not $listText -and $NoAutoDelete) {
    Stop-Setup "there is nothing to set: no key, no term list, and -NoAutoDelete"
}

# --- The repositories. ---
$targets = New-Object System.Collections.Generic.List[string]
foreach ($r in $Repo) {
    foreach ($part in ([string]$r -split ',')) { if ($part.Trim()) { $targets.Add($part.Trim()) } }
}
if ($All) {
    $listArgs = @('repo', 'list')
    if ($Owner) { $listArgs += $Owner }
    $listArgs += @('--limit', '1000', '--no-archived', '--json', 'nameWithOwner', '--jq', '.[].nameWithOwner')
    $names = & $GhExe @listArgs 2>$null
    if ($LASTEXITCODE -ne 0) { Stop-Setup "the repositories could not be listed (gh repo list failed; check gh auth status)" }
    foreach ($n in @($names)) { if ($n -and ([string]$n).Trim()) { $targets.Add(([string]$n).Trim()) } }
}
if ($targets.Count -eq 0) {
    Stop-Setup "no repository given; use -Repo <owner>/<name> or -All"
}
foreach ($t in $targets) {
    if ($t -notmatch '^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._-]+$') { Stop-Setup "'$t' is not a repository name of the form owner/name" }
}

$steps = New-Object System.Collections.Generic.List[string]
if ($keyText) { $steps.Add('PRIVACY_HMAC_KEY') }
if ($listText) { $steps.Add('PRIVACY_TERMS') }
if (-not $NoAutoDelete) { $steps.Add('auto-delete of merged branches') }
Write-Host ("Setting:    {0}, in {1} repositories." -f ($steps -join ', '), $targets.Count)
Write-Host ""

# Runs one GitHub CLI call, with StdinText (if any) on its standard input. Returns $null
# on success, or the CLI's first line of output, which names the problem but never
# the value sent on standard input.
#
# Text piped to a program is written with the console's input encoding. Where that
# is UTF-8, Windows PowerShell 5.1 puts a byte-order mark in front of it, GitHub
# stores the mark as part of the secret, and the key no longer decodes. So the
# encoding is UTF-8 without the mark for the length of the call, and restored after.
# Where no console encoding can be set, the call goes ahead as it is.
function Invoke-Gh([string[]]$Arguments, [string]$StdinText) {
    if ($null -ne $StdinText -and $StdinText -ne '') {
        $savedEncoding = $null
        try {
            $savedEncoding = [Console]::InputEncoding
            [Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false)
        } catch {
            $savedEncoding = $null
        }
        try {
            $out = $StdinText | & $GhExe @Arguments 2>&1 | Out-String
        } finally {
            if ($savedEncoding) { try { [Console]::InputEncoding = $savedEncoding } catch { } }
        }
    } else {
        $out = & $GhExe @Arguments 2>&1 | Out-String
    }
    if ($LASTEXITCODE -eq 0) { return $null }
    $first = ($out -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 1)
    if (-not $first) { $first = "exit code $LASTEXITCODE" }
    return ([string]$first).Trim()
}

$failed = 0
foreach ($t in $targets) {
    if ($DryRun) {
        Write-Host "  $t -- would set: $($steps -join ', ')"
        continue
    }
    $problem = $null
    $done = New-Object System.Collections.Generic.List[string]
    if ($keyText) {
        $p = Invoke-Gh @('secret', 'set', 'PRIVACY_HMAC_KEY', '--repo', $t) $keyText
        if ($p) { $problem = "PRIVACY_HMAC_KEY: $p" } else { $done.Add('key') }
    }
    if (-not $problem -and $listText) {
        $p = Invoke-Gh @('secret', 'set', 'PRIVACY_TERMS', '--repo', $t) $listText
        if ($p) { $problem = "PRIVACY_TERMS: $p" } else { $done.Add('term list') }
    }
    if (-not $problem -and -not $NoAutoDelete) {
        $p = Invoke-Gh @('api', '-X', 'PATCH', "repos/$t", '-F', 'delete_branch_on_merge=true', '--silent') $null
        if ($p) { $problem = "auto-delete: $p" } else { $done.Add('auto-delete') }
    }
    if ($problem) {
        $failed++
        Write-Host "  $t -- FAILED at $problem" -ForegroundColor Red
    } else {
        Write-Host "  $t -- $($done -join ', ')" -ForegroundColor Green
    }
}

Write-Host ""
if ($DryRun) {
    Write-Host "Dry run: nothing was changed."
    exit 0
}
if ($failed -gt 0) {
    Write-Host "$failed of $($targets.Count) repositories failed; the others are set. Re-run for the failed ones once the problem is fixed." -ForegroundColor Red
    exit 1
}
Write-Host "Done: $($targets.Count) repositories."
if ($keyText) {
    Write-Host "The next push to each repository with the privacy Action prints fingerprint-v1 in its first step; it must match the one above."
}
exit 0
