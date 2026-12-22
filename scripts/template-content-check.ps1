[CmdletBinding()]
param(
    [switch]$Staged,
    [string[]]$Commits = @(),
    [switch]$All,
    [switch]$RequireKey,
    [switch]$HideLabels
)

# Checks the content of files -- not only commit messages -- for the owner's listed
# terms, in the template repository only. It backs ROUTING.md's first Hard
# Constraint: while TEMPLATE.md exists at the repository root, nothing personal or
# specific to one fork goes into any file. A fork deletes TEMPLATE.md, and there
# this script does nothing, because a fork holds its owner's own material.
#
#   -Staged    the lines the staged changes add (the pre-commit hook, and
#              scripts/commit-push.ps1 once it has staged)
#   -Commits   the lines each commit adds (the pre-push hook, the GitHub Action)
#   -All       every line of every tracked file: a one-off scan, e.g. after a term
#              list is first enrolled, of what is already there
#
# Terms only, from the same sources as scripts/privacy-check.ps1 (privacy-lib.ps1,
# Read-PrivacyTermSources). Not the shape patterns: the template's documentation
# holds invented example addresses and numbers on purpose, and shapes would flag
# them on every edit. A name that is not on the list is not caught; that stays a
# judgement.
#
# One exception, from the same Hard Constraint: the owner's own name may stand as
# copyright holder and credited author. A line in LICENSE that starts with
# "Copyright (c) ", and a line in README.md that starts with "Copyright (c) " or
# "ctxarx by ", is not checked. Nothing else is exempt: the same name anywhere else,
# in those files or any other, is still refused.
#
# Output names the file, the line and the term's label -- or only "a listed term"
# with -HideLabels -- never the text. No terms: nothing to do, and no key needed.
# Terms but no usable key: a local run warns that file content was NOT checked;
# with -RequireKey, or under GitHub Actions, the run fails.
#
# Exit 0 = clean, or nothing to check. Exit 1 = a listed term found, or a key
# required and missing.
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

$repoRoot = Split-Path $PSScriptRoot -Parent
if (-not (Test-Path -LiteralPath ([System.IO.Path]::Combine($repoRoot, 'TEMPLATE.md')))) { exit 0 }
if (-not $gitExe) {
    Write-Host "template-content-check: no git executable found -- file content was NOT checked." -ForegroundColor Yellow
    if ($requireKey) { exit 1 }
    exit 0
}

$list = Read-PrivacyTermSources $gitExe $repoRoot
foreach ($source in $list.Sources) {
    if ($source.Missing) {
        Write-Host "template-content-check: git config $($source.Name) names a file that does not exist -- those terms were NOT checked." -ForegroundColor Yellow
    }
    if ($source.Malformed -gt 0) {
        Write-Host "template-content-check: $($source.Malformed) malformed row(s) in $($source.Name) were ignored (not shown)." -ForegroundColor Yellow
    }
}
if ($list.Map.Count -eq 0) { exit 0 }

$key = Get-PrivacyKey $gitExe $repoRoot
if ($null -eq $key.Bytes) {
    if ($requireKey) {
        Write-Host ""
        Write-Host "BLOCKED: $($key.Problem) -- the term list has entries, but file content cannot be" -ForegroundColor Red
        Write-Host "checked without the key. In GitHub Actions, set the repository secret PRIVACY_HMAC_KEY." -ForegroundColor Red
        Write-Host ""
        exit 1
    }
    Write-Host "template-content-check: $($key.Problem) -- file content was NOT checked for listed terms." -ForegroundColor Yellow
    exit 0
}
$hmac = New-PrivacyHmac $key.Bytes

$findings = New-Object System.Collections.Generic.List[object]
$seen = New-Object 'System.Collections.Generic.HashSet[string]'

function Add-Finding([string]$Where, [string]$Label) {
    if ($HideLabels) { $Label = 'a listed term' }
    if ($seen.Add("$Where|$Label")) { $findings.Add([PSCustomObject]@{ Where = $Where; Label = $Label }) }
}

# The owner's credit lines (see the header): exact files, exact line starts.
function Test-CreditLine([string]$Path, [string]$Text) {
    $t = $Text.TrimStart()
    if ($Path -ceq 'LICENSE') { return $t.StartsWith('Copyright (c) ', [System.StringComparison]::Ordinal) }
    if ($Path -ceq 'README.md') {
        return ($t.StartsWith('Copyright (c) ', [System.StringComparison]::Ordinal) -or
                $t.StartsWith('ctxarx by ', [System.StringComparison]::Ordinal))
    }
    return $false
}

# One line of file content. Fails closed: an internal error blocks the line, and
# only the error's type and script line are shown.
function Test-ContentLine([string]$Text, [string]$Where, [string]$Path) {
    if (-not $Text.Trim()) { return }
    if (Test-CreditLine $Path $Text) { return }
    try {
        foreach ($label in (Get-PrivacyTermLabels $hmac $list.Map $Text)) { Add-Finding $Where $label }
    } catch {
        $detail = $_.Exception.GetType().Name + ' at ' + [System.IO.Path]::GetFileName($_.InvocationInfo.ScriptName) + ':' + $_.InvocationInfo.ScriptLineNumber
        Add-Finding $Where "the check failed here ($detail), so this line is not cleared"
    }
}

# The added lines of a unified diff with no context lines (-U0), with their line
# numbers in the new file. Only a line that starts a file's diff header can set
# the file, so an added line that happens to begin with "++" is still content.
function Test-DiffFile([string]$DiffPath, [string]$Prefix) {
    $path = $null; $lineNo = 0; $inHeader = $false
    foreach ($line in [System.IO.File]::ReadAllLines($DiffPath, [System.Text.Encoding]::UTF8)) {
        if ($line.StartsWith('diff --git ')) { $inHeader = $true; $path = $null; continue }
        if ($line -match '^@@ -[0-9]+(?:,[0-9]+)? \+([0-9]+)(?:,[0-9]+)? @@') {
            $inHeader = $false; $lineNo = [int]$Matches[1]; continue
        }
        if ($inHeader) {
            if ($line.StartsWith('+++ ')) {
                $p = $line.Substring(4).Trim('"')
                if ($p -eq '/dev/null') { $path = $null } else { $path = ($p -replace '^b/', '') }
            }
            continue
        }
        if ($line.StartsWith('+')) {
            if ($path) { Test-ContentLine $line.Substring(1) "$Prefix${path}:$lineNo" $path }
            $lineNo++
        }
    }
}

$diffArgs = @('--no-color', '--no-ext-diff', '-U0', '--src-prefix=a/', '--dst-prefix=b/')
$tmp = [System.IO.Path]::GetTempFileName()
try {
    if ($Staged) {
        & $gitExe -C $repoRoot diff --cached @diffArgs "--output=$tmp" 2>$null
        Test-DiffFile $tmp ''
    }
    foreach ($sha in $Commits) {
        if (-not $sha) { continue }
        $short = (& $gitExe -C $repoRoot rev-parse --short $sha 2>$null)
        & $gitExe -C $repoRoot show --format= -m --first-parent @diffArgs "--output=$tmp" $sha 2>$null
        Test-DiffFile $tmp "commit $short "
    }
    if ($All) {
        foreach ($rel in @(& $gitExe -C $repoRoot ls-files 2>$null)) {
            $full = [System.IO.Path]::Combine($repoRoot, $rel)
            if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { continue }
            if ((Get-Item -LiteralPath $full -Force).Length -gt 2MB) { continue }
            $bytes = [System.IO.File]::ReadAllBytes($full)
            if ([Array]::IndexOf($bytes, [byte]0, 0, [Math]::Min($bytes.Length, 8000)) -ge 0) { continue }
            $lines = [System.Text.Encoding]::UTF8.GetString($bytes) -split "`r?`n"
            for ($i = 0; $i -lt $lines.Count; $i++) { Test-ContentLine $lines[$i] "${rel}:$($i + 1)" $rel }
        }
    }
} finally {
    Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
}

if ($findings.Count -eq 0) { exit 0 }

Write-Host ""
Write-Host "BLOCKED: a listed term in the content of files in the template repository" -ForegroundColor Red
Write-Host ""
foreach ($f in $findings) { Write-Host "  $($f.Where) -- $($f.Label)" -ForegroundColor Red }
Write-Host ""
Write-Host "Nothing above repeats the text. While TEMPLATE.md exists, nothing personal or" -ForegroundColor Yellow
Write-Host "specific to one fork goes into any file here (ROUTING.md, first Hard Constraint)." -ForegroundColor Yellow
Write-Host "Remove the text or make it general: a role instead of a name, 'a fork' instead of" -ForegroundColor Yellow
Write-Host "its name. A common word that happens to be on the list is reworded too, or the" -ForegroundColor Yellow
Write-Host "owner takes it off the list. There is no override; --no-verify needs the human's" -ForegroundColor Yellow
Write-Host "explicit decision for that commit." -ForegroundColor Yellow
Write-Host ""
exit 1
