[CmdletBinding()]
param(
    [switch]$Test,
    [switch]$FromClipboard,
    [string]$RemoveLabel,
    [string]$ListPath
)

# Adds terms to the hashed term list that scripts/privacy-check.ps1 checks git
# metadata against: names, addresses, email addresses, phone, ID and account
# numbers, dates of birth, employers, contacts. Run by a person, in a terminal:
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/privacy-enrol.ps1
#   pwsh -NoProfile -File scripts/privacy-enrol.ps1
#
# Each value is typed or pasted at a hidden prompt. It is never shown, logged or
# stored: only HMAC-SHA256 hashes of its normalised forms are written, with a
# neutral label and a scope, to a term list. Which list:
#   - the file named by git config privacy.listPath, outside every repository. The
#     recommended place: every repository on the machine is checked against it,
#     and nothing about the terms is committed anywhere. GitHub Actions and cloud
#     sessions get the same rows as PRIVACY_TERMS (Architecture.md section 6);
#   - otherwise this repository's own .privacy/denylist.csv, committed with it, so
#     its labels and size are readable by anyone who can read the repository;
#   - or any file given with -ListPath, e.g. a scratch file for a trial.
# The template ships an empty list and never syncs one to forks.
#
# Scope, per value: "message" for anything personal (checked in git metadata in
# every repository, and in file content in the template); "message+files" the
# same, marked as also worth checking in a fork's files if that is ever built;
# "template" for a term that is fine in its own fork but must never appear in the
# template, such as a fork's name -- checked only where TEMPLATE.md exists. The key is read the same way the check
# reads it -- PRIVACY_HMAC_KEY, else git config privacy.hmacKey -- and its
# fingerprint-v1 is shown first, so a wrong key is caught before anything is added.
#
# -FromClipboard      enrol a whole list at once: copy it in the password manager,
#                     then run this. One entry per line, "value - label - scope",
#                     separated by an em dash, an en dash or "--". The clipboard is
#                     read and cleared straight away. Before anything is written it
#                     shows each label with its count, and skipped lines by number
#                     only, and waits for "yes". Labels are made short and neutral
#                     (scripts/privacy-lib.ps1, ConvertFrom-PrivacyImportText).
# -Test               type a line at a hidden prompt, the way it might appear in a
#                     commit message, and see which labels and shapes the check
#                     would report for it. Writes nothing.
# -RemoveLabel <l>    remove every row with that label, after confirmation.
# -ListPath <path>    use another list file, e.g. a scratch file for a trial run.
#
# Refuses to run when its input is redirected: values must come from a person at a
# keyboard, never from a pipe, a file or another program.
#
# What the check can match is decided in scripts/privacy-lib.ps1. In short: a value
# of at most four words; an email address or a domain; a number, with its spaces,
# dashes, dots and +45 prefix ignored; a date in a common format. Enrol a longer
# address as its parts (street and number, postcode and town).

$ErrorActionPreference = 'Continue'

if ([Console]::IsInputRedirected) {
    Write-Host "privacy-enrol: input is redirected. Run it yourself in a terminal and type or" -ForegroundColor Red
    Write-Host "paste each value at the hidden prompt; values are never accepted from a pipe," -ForegroundColor Red
    Write-Host "a file or another program." -ForegroundColor Red
    exit 1
}

. (Join-Path $PSScriptRoot 'privacy-lib.ps1')

$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}

# Which list: -ListPath if given; else the file outside every repository named by
# git config privacy.listPath; else this repository's own .privacy/denylist.csv.
$repoRoot = Split-Path $PSScriptRoot -Parent
$repoList = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($repoRoot, '.privacy', 'denylist.csv'))
$externalList = Get-PrivacyListPath $gitExe $repoRoot
if ($externalList) { $externalList = [System.IO.Path]::GetFullPath($externalList) }
if ($ListPath) {
    $listFile = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ListPath))
} elseif ($externalList) {
    $listFile = $externalList
} else {
    $listFile = $repoList
}
if ($listFile -eq $repoList) { $listKind = 'repo' }
elseif ($externalList -and $listFile -eq $externalList) { $listKind = 'external' }
else { $listKind = 'other' }

# After a write: what to do with the list now, and whether it still fits in a
# GitHub secret (48 KB).
function Write-ListNextSteps {
    if ($listKind -eq 'repo') {
        Write-Host "It holds hashes and labels only. Commit and push it like any other change."
        Write-Host "Its labels and size are readable by anyone who can read this repository." -ForegroundColor Yellow
    } elseif ($listKind -eq 'external') {
        Write-Host "This list is outside every repository, so there is nothing to commit. To update"
        Write-Host "GitHub Actions and cloud sessions, set it again as PRIVACY_TERMS (Architecture.md section 6)."
    } else {
        Write-Host "This is not the repository's own list, so nothing here needs committing."
    }
    if ((Test-Path -LiteralPath $listFile) -and (Get-Item -LiteralPath $listFile).Length -gt 45000) {
        Write-Host "The list is now $([Math]::Round((Get-Item -LiteralPath $listFile).Length / 1024)) KB; a GitHub secret holds at most 48 KB." -ForegroundColor Yellow
    }
}

function Read-HiddenValue([string]$Prompt) {
    $secure = Read-Host -Prompt $Prompt -AsSecureString
    if ($null -eq $secure -or $secure.Length -eq 0) { return '' }
    if ($PSVersionTable.PSVersion.Major -ge 7) {
        return (ConvertFrom-SecureString -SecureString $secure -AsPlainText)
    }
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Read-YesNo([string]$Prompt) {
    $answer = Read-Host -Prompt "$Prompt (y/N)"
    return ($answer -match '^\s*(y|yes|j|ja)\s*$')
}

Write-Host ""
Write-Host "Term list: $listFile"
if ($listKind -eq 'repo') {
    Write-Host "           This repository's own list, committed with it. To keep terms out of every" -ForegroundColor Yellow
    Write-Host "           repository instead, set git config privacy.listPath (Architecture.md section 6)." -ForegroundColor Yellow
} elseif ($listKind -eq 'external') {
    Write-Host "           Outside every repository (git config privacy.listPath)."
}

# --- Removing a label needs no key. ---
if ($RemoveLabel) {
    $list = Read-PrivacyDenylist $listFile
    $count = @($list.Map.Values | Where-Object { $_ -ceq $RemoveLabel }).Count
    if ($count -eq 0) {
        Write-Host "No rows are labelled '$RemoveLabel'. Nothing removed." -ForegroundColor Yellow
        exit 0
    }
    if (-not (Read-YesNo "Remove $count row(s) labelled '$RemoveLabel'?")) {
        Write-Host "Nothing removed."
        exit 0
    }
    $removed = Remove-PrivacyDenylistLabel $listFile $RemoveLabel
    Write-Host "Removed $removed row(s) labelled '$RemoveLabel'." -ForegroundColor Green
    exit 0
}

$key = Get-PrivacyKey $gitExe $repoRoot
if ($null -eq $key.Bytes) {
    Write-Host "privacy-enrol: $($key.Problem)." -ForegroundColor Red
    Write-Host "Set the key first: git config --global privacy.hmacKey, or PRIVACY_HMAC_KEY." -ForegroundColor Red
    exit 1
}
$hmac = New-PrivacyHmac $key.Bytes
Write-Host "Key:       $($key.Source), fingerprint-v1 $(Get-PrivacyFingerprint $key.Bytes)"
Write-Host "           If that is not the fingerprint you expect, stop now with Ctrl+C." -ForegroundColor Yellow

$list = Read-PrivacyDenylist $listFile
if ($list.Malformed -gt 0) {
    Write-Host "$($list.Malformed) malformed row(s) in the list are ignored (not shown)." -ForegroundColor Yellow
}
Write-Host "Entries:   $($list.Map.Count)"
Write-Host ""

# --- -Test: report what the check would say about a line, without writing. With
#     -ListPath, against that list only; otherwise against every source the check
#     reads in this repository. ---
if ($Test) {
    $testMap = $list.Map
    if (-not $ListPath) {
        $testMap = (Read-PrivacyTermSources $gitExe $repoRoot).Map
        Write-Host "Testing against every term source the check reads here: $($testMap.Count) entries."
    }
    Write-Host "Type or paste a line as it might appear in a commit message. It is not shown."
    Write-Host "An empty line ends."
    while ($true) {
        $line = Read-HiddenValue 'Line to test'
        if (-not $line) { break }
        $shapes = Get-PrivacyShapeLabels $line
        $terms = Get-PrivacyTermLabels $hmac $testMap $line
        $line = $null
        if ($shapes.Count -eq 0 -and $terms.Count -eq 0) {
            Write-Host "  Not caught: no shape and no enrolled term." -ForegroundColor Yellow
        }
        foreach ($t in $terms) { Write-Host "  Caught: [term]  $t" -ForegroundColor Green }
        foreach ($s in $shapes) { Write-Host "  Caught: [shape] $s" -ForegroundColor Green }
    }
    exit 0
}

# --- -FromClipboard: the whole list at once. ---
if ($FromClipboard) {
    $raw = [string](Get-Clipboard -Raw)
    try { Set-Clipboard -Value ' ' } catch { }
    $parsed = ConvertFrom-PrivacyImportText $raw
    $raw = $null
    $plan = Get-PrivacyImportPlan $parsed
    Write-Host "Read the clipboard and cleared it."
    if ($plan.EntryCount -eq 0) {
        Write-Host "No entries found: each line must be 'value - label - scope', separated by an em dash, an en dash or '--'." -ForegroundColor Yellow
        Write-Host "Nothing written."
        exit 1
    }

    Write-Host ""
    foreach ($l in $plan.Lines) {
        if ($l.Warn) { Write-Host $l.Text -ForegroundColor Yellow } else { Write-Host $l.Text }
    }
    $usable = $plan.Usable
    Write-Host ""
    $answer = Read-Host -Prompt "Type yes to enrol these into $listFile"
    if ($answer.Trim() -ne 'yes') {
        $usable = $null; $plan = $null; $parsed = $null
        Write-Host "Nothing written."
        exit 0
    }

    $known = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($h in $list.Map.Keys) { [void]$known.Add($h) }
    $rows = New-Object System.Collections.Generic.List[string]
    $present = 0
    foreach ($e in $usable) {
        $result = Get-PrivacyNewRows $hmac $e.Value $e.Label $e.Scope $known
        foreach ($r in $result.Rows) { $rows.Add($r) }
        $present += $result.AlreadyPresent
    }
    $usable = $null; $plan = $null; $parsed = $null
    Add-PrivacyDenylistRows $listFile $rows.ToArray()
    Write-Host ""
    Write-Host "Added $($rows.Count) row(s) to $listFile; $present form(s) were already on it." -ForegroundColor Green
    Write-ListNextSteps
    Write-Host ""
    Write-Host "If Windows clipboard history is on (Win+V), open it and delete the copied note there too." -ForegroundColor Yellow
    exit 0
}

# --- Enrolment. Each value is written as soon as it is labelled, so stopping
#     part-way loses nothing already entered. ---
$known = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($h in $list.Map.Keys) { [void]$known.Add($h) }
$usedLabels = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($l in $list.Map.Values) { [void]$usedLabels.Add($l) }
$added = 0

Write-Host "Type or paste each value at the hidden prompt. Nothing you type is shown."
Write-Host "An empty value ends."
while ($true) {
    Write-Host ""
    $value = Read-HiddenValue 'Value'
    if (-not $value) { break }

    $base = ConvertTo-PrivacyBase $value
    if (($base -replace '[^\p{L}\p{N}]', '').Length -lt 3) {
        Write-Host "  Too short: fewer than three letters or digits would match far too much. Skipped." -ForegroundColor Yellow
        $value = $null
        continue
    }
    $words = Get-PrivacyWords $base
    $isSingleToken = ($base -notmatch ' ')
    $isNumber = ($base -match '^\+?[0-9][0-9 .\-/()]*$')
    $dates = New-Object 'System.Collections.Generic.HashSet[string]'
    Add-PrivacyDates $dates $base
    if ($words.Count -gt 4 -and -not $isSingleToken -and -not $isNumber -and $dates.Count -eq 0) {
        Write-Host "  $($words.Count) words: the check matches at most four in a row, so this would" -ForegroundColor Yellow
        Write-Host "  not be caught as a whole. Enrol its parts instead (street and number," -ForegroundColor Yellow
        Write-Host "  postcode and town)." -ForegroundColor Yellow
        if (-not (Read-YesNo '  Enrol it anyway?')) { $value = $null; continue }
    }
    if ($words.Count -eq 1 -and $base -match '^[\p{L}]+$') {
        Write-Host "  One word: it will be caught wherever it appears as a word, including inside" -ForegroundColor Yellow
        Write-Host "  folder and branch names. Avoid common first names, and any name that is part" -ForegroundColor Yellow
        Write-Host "  of a repository's name." -ForegroundColor Yellow
    }

    while ($true) {
        $label = (Read-Host -Prompt '  Label (neutral -- it is tracked and printed, e.g. person-1)').Trim()
        $problem = Test-PrivacyLabel $label $value
        if (-not $problem) { break }
        Write-Host "  $problem" -ForegroundColor Yellow
    }
    $scope = (Read-Host -Prompt '  Scope: message, message+files, or template [message]').Trim()
    if (-not $scope) { $scope = 'message' }
    while ($scope -notmatch $PrivacyScopePattern) {
        $scope = (Read-Host -Prompt '  Type message, message+files or template').Trim()
    }

    $result = Get-PrivacyNewRows $hmac $value $label $scope $known
    $value = $null
    $base = $null
    Add-PrivacyDenylistRows $listFile $result.Rows
    $added += $result.Rows.Count
    $note = ''
    if (-not $usedLabels.Add($label)) { $note = " (label already in use; added to it)" }
    Write-Host ("  " + $label + ": " + $result.Rows.Count + " hash(es) added, " + $result.AlreadyPresent + " already on the list" + $note) -ForegroundColor Green
}

Write-Host ""
if ($added -gt 0) {
    Write-Host "Added $added row(s) to $listFile." -ForegroundColor Green
    Write-ListNextSteps
} else {
    Write-Host "Nothing added."
}
exit 0
