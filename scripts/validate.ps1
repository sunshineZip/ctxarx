[CmdletBinding()]
param(
    [switch]$Strict,
    # Validate a different checkout than this script's own repo. Exists so a fork can be
    # measured without copying this file into it -- writing into another repo to run a
    # check there is how a read-only guest gets accidentally dirtied.
    [string]$RepoRoot
)

$ErrorCount = 0
$WarningCount = 0

function Add-ValidationError {
    param([string]$Message)
    $script:ErrorCount++
    Write-Host "ERROR: $Message" -ForegroundColor Red
}

function Add-ValidationWarning {
    param([string]$Message)
    $script:WarningCount++
    Write-Host "WARNING: $Message" -ForegroundColor Yellow
}

$repoRoot = if ($RepoRoot) { (Resolve-Path -LiteralPath $RepoRoot).Path } else { Split-Path -Parent $PSScriptRoot }
$projectsPath = Join-Path $repoRoot "projects"
$knowledgePath = Join-Path $repoRoot "knowledge"
$libraryPath = Join-Path $repoRoot "library"
$copilotInstructionsPath = Join-Path $repoRoot ".github\copilot-instructions.md"

# --- The only place this script learns what "now" is. Every date check before today
#     compared dates in the repo against each other, so a repo whose dates were all
#     consistently wrong passed clean forever. See the passed-date and future-date
#     checks below, and the date line sync-check.ps1 prints at session start. ---
$today = (Get-Date).Date

# --- Windows PowerShell 5.1 compatibility. This repo is used from at least three
#     environments (a Linux container with pwsh 7, and Windows machines that may have
#     only the built-in Windows PowerShell 5.1). 5.1 runs on .NET Framework, which has
#     no [System.IO.Path]::GetRelativePath -- calling it there fails 73 times in one
#     run and every path-dependent check silently degrades. Substring off $repoRoot
#     instead: same result, works on both. See the "no non-ASCII in scripts" check at
#     the end of this file for the sibling compatibility rule and its full rationale. ---
function Get-RepoRelativePath {
    param([string]$FullPath)
    $prefix = $repoRoot.TrimEnd('\', '/')
    if ($FullPath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        return ($FullPath.Substring($prefix.Length).TrimStart('\', '/') -replace '\\', '/')
    }
    return ($FullPath -replace '\\', '/')
}

# --- Locate git rather than assuming it is on PATH, PATH first so Linux and any
#     normal Git for Windows install just work, then GitHub Desktop's bundled copy
#     (such as a Windows machine where GitHub Desktop is the only git). Without
#     this, a missing git left $LASTEXITCODE stale, $isGitRepo wrongly true, and the
#     append-only check below reported two files as edited that were untouched --
#     a validator that lies is worse than one that does not run. ---
$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}

# --- Git helpers, needed early by the pre-commit-hook-activation check
#     below as well as the append-only checks further down: compare the
#     working copy against the version committed at HEAD. This only
#     catches edits made since the last commit -- matches how this script
#     is actually used, immediately before each commit -- not full repo
#     history. ---
$isGitRepo = $false
if ($gitExe -and (Test-Path (Join-Path $repoRoot ".git"))) {
    & $gitExe -C $repoRoot rev-parse --is-inside-work-tree *> $null
    $isGitRepo = ($LASTEXITCODE -eq 0)
}
if (-not $gitExe) {
    Add-ValidationWarning "git executable not found -- the append-only and hook-activation checks were skipped this run. Install Git for Windows, or run this from an environment with git on PATH."
}

function Get-GitHeadContent {
    param([string]$RelativePath)
    # --- Read git's stdout as UTF-8 explicitly. Windows PowerShell 5.1 decodes native
    #     command output with the console codepage (OEM 437/850 by default), which mangles
    #     every non-ASCII byte -- and since the comparison below is exact, that made all 17
    #     files containing an em dash in their Version History look edited when nothing had
    #     been touched. ProcessStartInfo.ArgumentList does not exist on .NET Framework, so
    #     the argument string is quoted by hand. ---
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $gitExe
    $psi.Arguments = "-C `"$repoRoot`" show `"HEAD:$RelativePath`""
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.CreateNoWindow = $true

    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    [void]$proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) { return $null }
    return ($stdout -replace "`r`n", "`n").TrimEnd("`n")
}

function Test-LinesAppendOnly {
    param([string[]]$OldLines, [string[]]$NewLines)
    if ($NewLines.Count -lt $OldLines.Count) { return $false }
    for ($i = 0; $i -lt $OldLines.Count; $i++) {
        if ($NewLines[$i] -ne $OldLines[$i]) { return $false }
    }
    return $true
}

Write-Host "ctxarx - Repo Validation"
Write-Host "Root: $repoRoot"
Write-Host ""

# --- Required root files ---
foreach ($file in @("README.md", "ROUTING.md", "Architecture.md", "MarkdownConventions.md")) {
    if (-not (Test-Path (Join-Path $repoRoot $file))) {
        Add-ValidationError "Missing root file: $file"
    }
}

if (-not (Test-Path $copilotInstructionsPath)) {
    Add-ValidationError "Missing entry point: .github\copilot-instructions.md"
}
# Claude Code's entry point: the one file it loads by itself, which sends a session
# to ROUTING.md. Without it, nothing makes a Claude Code session read the routing.
if (-not (Test-Path (Join-Path $repoRoot "CLAUDE.md"))) {
    Add-ValidationError "Missing entry point: CLAUDE.md"
}
# The entry point for every AI tool: CLAUDE.md imports it and the Copilot file
# points to it, so without it neither leads anywhere.
if (-not (Test-Path (Join-Path $repoRoot "AGENTS.md"))) {
    Add-ValidationError "Missing entry point: AGENTS.md"
}

# --- Git hooks: files must exist, and hooksPath must actually be
#     activated (git config core.hooksPath) for either to run. See
#     Architecture.md section 6. ---
if (-not (Test-Path (Join-Path $repoRoot ".githooks\pre-commit"))) {
    Add-ValidationError "Missing .githooks/pre-commit"
}
if (-not (Test-Path (Join-Path $repoRoot "scripts\pre-commit-check.ps1"))) {
    Add-ValidationError "Missing scripts/pre-commit-check.ps1"
}
if (-not (Test-Path (Join-Path $repoRoot ".githooks\pre-push"))) {
    Add-ValidationError "Missing .githooks/pre-push"
}
if (-not (Test-Path (Join-Path $repoRoot "scripts\pre-push-check.ps1"))) {
    Add-ValidationError "Missing scripts/pre-push-check.ps1"
}
if (-not (Test-Path (Join-Path $repoRoot ".githooks\commit-msg"))) {
    Add-ValidationError "Missing .githooks/commit-msg"
}
if (-not (Test-Path (Join-Path $repoRoot "scripts\commit-metadata-check.ps1"))) {
    Add-ValidationError "Missing scripts/commit-metadata-check.ps1"
}
# The git metadata privacy check: called by the commit-msg and pre-push hooks and
# by commit-push.ps1, so a missing file breaks all three.
# The term list itself is not required: it is fork-owned, and the check treats a
# missing list as empty.
foreach ($privacyFile in @("scripts\privacy-check.ps1", "scripts\privacy-lib.ps1", "scripts\privacy-enrol.ps1", "scripts\privacy-check-test.ps1",
                           "scripts\privacy-action.ps1", "scripts\template-content-check.ps1", ".github\workflows\privacy-check.yml")) {
    if (-not (Test-Path (Join-Path $repoRoot $privacyFile))) {
        Add-ValidationError ("Missing " + ($privacyFile -replace '\\', '/'))
    }
}
# Every row of the hashed term list must be readable. The check skips a malformed
# row and reports only a count, so a damaged row would leave its term unchecked
# without anyone noticing. Patterns mirror scripts/privacy-lib.ps1. Rows are never
# printed: a damaged row could hold anything.
$denylistPath = Join-Path $repoRoot ".privacy\denylist.csv"
if (Test-Path $denylistPath) {
    $denylistLines = [System.IO.File]::ReadAllLines($denylistPath, [System.Text.Encoding]::UTF8)
    if ($denylistLines.Count -eq 0 -or $denylistLines[0].Trim() -ne 'hmac_sha256,label,scope') {
        Add-ValidationError ".privacy/denylist.csv: the first line must be the header 'hmac_sha256,label,scope'"
    }
    $malformedRows = 0
    for ($i = 1; $i -lt $denylistLines.Count; $i++) {
        $row = $denylistLines[$i].Trim()
        if (-not $row -or $row.StartsWith('#')) { continue }
        if ($row -cnotmatch '^[0-9a-f]{64},[A-Za-z0-9][A-Za-z0-9 _-]{0,39},(message|message\+files|template)$') { $malformedRows++ }
    }
    if ($malformedRows -gt 0) {
        Add-ValidationError ".privacy/denylist.csv: $malformedRows malformed row(s), not shown -- scripts/privacy-check.ps1 skips them, so their terms go unchecked. Remove the label with scripts/privacy-enrol.ps1 -RemoveLabel and enrol it again."
    }
}
if (-not (Test-Path (Join-Path $repoRoot "scripts\sync-check.ps1"))) {
    Add-ValidationError "Missing scripts/sync-check.ps1"
}
if ($isGitRepo) {
    $hooksPath = (& $gitExe -C $repoRoot config --get core.hooksPath 2>$null)
    if ($hooksPath -ne ".githooks") {
        Add-ValidationWarning "core.hooksPath is not set to '.githooks' in this clone -- the pre-commit, commit-msg and pre-push hooks are all inactive here. Run: git config core.hooksPath .githooks"
    }
    # The executable bit, as git stores it. On Linux and macOS git skips a hook
    # that is not executable, printing only a hint, and Claude Code cannot start
    # the session-start hook at all. A commit made where file modes are not
    # recorded (core.fileMode false, as on Windows) keeps whatever the index
    # says, so the index is what is checked, and it reads the same everywhere.
    foreach ($hookFile in @(".githooks/pre-commit", ".githooks/commit-msg", ".githooks/pre-push", ".claude/hooks/session-start.sh")) {
        $staged = "$(& $gitExe -C $repoRoot ls-files -s -- $hookFile 2>$null)"
        if ($staged -and $staged -notmatch '^100755 ') {
            Add-ValidationError "'$hookFile' is stored without the executable bit, so it never runs on Linux or macOS. Run: git update-index --chmod=+x $hookFile"
        }
    }
}

# --- knowledge/flow/ ---
$flowPath = Join-Path $knowledgePath "flow"
foreach ($file in @("operating-principles.md", "turn-protocol.md", "routing-rules.md", "project-types.md", "upstream-sync.md")) {
    if (-not (Test-Path (Join-Path $flowPath $file))) {
        Add-ValidationError "Missing knowledge/flow file: $file"
    }
}

# --- knowledge/domains/ ---
$domainsPath = Join-Path $knowledgePath "domains"
if (-not (Test-Path (Join-Path $domainsPath "index.md"))) {
    Add-ValidationError "Missing knowledge/domains/index.md"
}
if (-not (Test-Path (Join-Path $domainsPath "authoring-guidelines.md"))) {
    Add-ValidationWarning "Missing knowledge/domains/authoring-guidelines.md"
}

$domainDirs = Get-ChildItem -Path $domainsPath -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne "_template" }
foreach ($domainDir in $domainDirs) {
    $descPath = Join-Path $domainDir.FullName "description.md"
    $knowledgeFilePath = Join-Path $domainDir.FullName "knowledge.md"
    if (-not (Test-Path $descPath)) {
        Add-ValidationWarning "Domain '$($domainDir.Name)' is missing description.md"
    }
    if (-not (Test-Path $knowledgeFilePath)) {
        Add-ValidationWarning "Domain '$($domainDir.Name)' is missing knowledge.md"
    }
}

# --- Shared regex fragment: a YYYY-MM-DD date, optionally followed by a
#     parenthetical annotation (e.g. a same-day second edit written as
#     "2026-05-14 (later)"). Used everywhere a header line's date field is
#     matched, so a trailing annotation doesn't silently break detection --
#     a bare-date assumption would break project Active/Retired detection
#     below and the turn-header regex further down alike. This is not a convention the template itself
#     defines or requires -- the existing version-number and turn-number
#     increments already disambiguate same-day multiple edits without
#     needing a date suffix at all -- but the regex should not silently
#     misparse if a fork uses one anyway. ---
$dateFieldPattern = '\d{4}-\d{2}-\d{2}(?:\s*\([^)]*\))?'

# --- projects/ ---
if (-not (Test-Path $projectsPath)) {
    Add-ValidationError "Missing projects folder"
}

$projectDirs = Get-ChildItem -Path $projectsPath -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne "_template" }
$activeProjects = @()
$retiredProjects = @()

foreach ($projectDir in $projectDirs) {
    $todoPath = Join-Path $projectDir.FullName "TODO.md"
    $sessionLogPath = Join-Path $projectDir.FullName "session-log.md"

    if (-not (Test-Path $todoPath)) {
        Add-ValidationWarning "Project '$($projectDir.Name)' is missing TODO.md"
    }
    if (-not (Test-Path $sessionLogPath)) {
        Add-ValidationWarning "Project '$($projectDir.Name)' is missing session-log.md"
    }

    if (Test-Path $todoPath) {
        $todoText = Get-Content -Path $todoPath -Raw -Encoding UTF8
        if ($todoText -match "(?mi)^Version\s+.+\|\s+$dateFieldPattern\s+\|\s+Active\s*`$") {
            $activeProjects += $projectDir.Name
        } elseif ($todoText -match "(?mi)^Version\s+.+\|\s+$dateFieldPattern\s+\|\s+Retired\s*`$") {
            $retiredProjects += $projectDir.Name
        }
    }
}

# --- Shared helper: strip fenced code blocks before scanning prose for
#     headings/fields/links, so a documentation *example* embedded in a
#     ``` fence (e.g. the template block in library/reference-index.md
#     itself) is never mistaken for a real entry or a real citation. ---
function Remove-CodeFences {
    param([string]$Text)
    return [regex]::Replace($Text, '(?s)```.*?```', '')
}

# --- Shared helper: parse a minimal YAML frontmatter block (key: value
#     pairs only, no nesting) from the very start of a file. Anchored to
#     the true start of the string so a document's own "---" section
#     separators are never mistaken for a frontmatter delimiter. ---
function Get-Frontmatter {
    param([string]$Text)
    $result = @{}
    $m = [regex]::Match($Text, '\A---\r?\n(.*?)\r?\n---\r?\n', 'Singleline')
    if (-not $m.Success) { return $result }
    foreach ($line in ($m.Groups[1].Value -split "`r?`n")) {
        $kv = [regex]::Match($line, '^([a-zA-Z0-9_-]+):\s*(.+?)\s*$')
        if ($kv.Success) {
            $result[$kv.Groups[1].Value] = $kv.Groups[2].Value
        }
    }
    return $result
}

# --- Shared helper: extract the Status field from a file's standard header
#     line ("Version X.Y | YYYY-MM-DD | Status"), used by the retirement
#     consistency checks below. See MarkdownConventions.md section 1. Uses the
#     shared $dateFieldPattern (defined above) rather than a bare-date
#     assumption, like the other date matches in this script. ---
function Get-HeaderStatus {
    param([string]$Text)
    $m = [regex]::Match($Text, "(?m)^Version\s+[\d.]+\s*\|\s*$dateFieldPattern\s*\|\s*(.+?)\s*`$")
    if ($m.Success) { return $m.Groups[1].Value.Trim() }
    return $null
}

# --- Shared helper: extract just the bare date from the same header line,
#     ignoring any trailing annotation. Used by the domain Last-Updated
#     staleness check below. ---
function Get-HeaderDate {
    param([string]$Text)
    $m = [regex]::Match($Text, '(?m)^Version\s+[\d.]+\s*\|\s*(\d{4}-\d{2}-\d{2})')
    if ($m.Success) { return $m.Groups[1].Value }
    return $null
}

# --- Frontmatter: domain files ---
# See MarkdownConventions.md section 1 (Frontmatter).
foreach ($domainDir in $domainDirs) {
    foreach ($fileName in @("description.md", "knowledge.md")) {
        $filePath = Join-Path $domainDir.FullName $fileName
        if (-not (Test-Path $filePath)) { continue }

        $fm = Get-Frontmatter -Text (Get-Content -Path $filePath -Raw -Encoding UTF8)
        if ($fm.Count -eq 0) {
            Add-ValidationError "'$($domainDir.Name)/$fileName' is missing frontmatter (expected type: domain, domain: $($domainDir.Name))"
            continue
        }
        if ($fm['type'] -ne 'domain') {
            Add-ValidationError "'$($domainDir.Name)/$fileName' frontmatter has type: $($fm['type']), expected 'domain'"
        }
        if ($fm['domain'] -ne $domainDir.Name) {
            Add-ValidationError "'$($domainDir.Name)/$fileName' frontmatter has domain: $($fm['domain']), expected '$($domainDir.Name)' (folder name mismatch)"
        }
    }

    $sourcesManifestPath = Join-Path (Join-Path $domainDir.FullName "sources") "manifest.md"
    if (Test-Path $sourcesManifestPath) {
        $fm = Get-Frontmatter -Text (Get-Content -Path $sourcesManifestPath -Raw -Encoding UTF8)
        if ($fm.Count -eq 0) {
            Add-ValidationError "'$($domainDir.Name)/sources/manifest.md' is missing frontmatter (expected type: source-manifest, domain: $($domainDir.Name))"
        } else {
            if ($fm['type'] -ne 'source-manifest') {
                Add-ValidationError "'$($domainDir.Name)/sources/manifest.md' frontmatter has type: $($fm['type']), expected 'source-manifest'"
            }
            if ($fm['domain'] -ne $domainDir.Name) {
                Add-ValidationError "'$($domainDir.Name)/sources/manifest.md' frontmatter has domain: $($fm['domain']), expected '$($domainDir.Name)' (folder name mismatch)"
            }
        }
    }
}

# --- Frontmatter: project files ---
foreach ($projectDir in $projectDirs) {
    foreach ($fileName in @("TODO.md", "session-log.md")) {
        $filePath = Join-Path $projectDir.FullName $fileName
        if (-not (Test-Path $filePath)) { continue }

        $fm = Get-Frontmatter -Text (Get-Content -Path $filePath -Raw -Encoding UTF8)
        if ($fm.Count -eq 0) {
            Add-ValidationError "'$($projectDir.Name)/$fileName' is missing frontmatter (expected type: project, project: $($projectDir.Name))"
            continue
        }
        if ($fm['type'] -ne 'project') {
            Add-ValidationError "'$($projectDir.Name)/$fileName' frontmatter has type: $($fm['type']), expected 'project'"
        }
        if ($fm['project'] -ne $projectDir.Name) {
            Add-ValidationError "'$($projectDir.Name)/$fileName' frontmatter has project: $($fm['project']), expected '$($projectDir.Name)' (folder name mismatch)"
        }
    }
}

# --- session-log.md: turn header format, sequential numbering, STATUS
#     signal presence/vocabulary, BLOCKED completeness, and append-only
#     integrity against the last commit. See knowledge/flow/turn-protocol.md
#     and operating-principles.md section 2. [HUMAN] turns are exempt from the
#     STATUS requirement -- real usage confirms the turn-protocol.md
#     [HUMAN] template carries none, and no-chaining is enforced by the
#     conversational medium itself (a new turn requires a new human
#     message), not by a "[HUMAN] Turn" log entry between every pair -- so
#     that pattern is not checked here. ---
$knownStatusSignals = @(
    'STATUS: BLOCKED',
    'STATUS: WAITING FOR HUMAN:',
    'STATUS: FLAG RAISED',
    'STATUS: CHECKPOINT',
    'STATUS: PROJECT COMPLETE',
    'STATUS: COMPLETE, SYSTEM FLAGS PENDING',
    'STATUS: RETURN TO PHASE'
)

foreach ($projectDir in $projectDirs) {
    $sessionLogPath = Join-Path $projectDir.FullName "session-log.md"
    if (-not (Test-Path $sessionLogPath)) { continue }
    $rawContent = Get-Content -Path $sessionLogPath -Raw -Encoding UTF8
    $scanText = Remove-CodeFences -Text $rawContent

    # \u2014 is the em dash turn-protocol.md section 1 mandates in the turn header, written as a
    # regex escape rather than the literal character so this file stays pure ASCII -- see
    # the non-ASCII script check near the end of this file for why that matters.
    $turnMatches = [regex]::Matches($scanText, "(?m)^## \[([^\]]+)\] \u2014 Turn (\d+) \| ($dateFieldPattern)\s*`$")
    $expectedNext = 1

    # --- A numbering break the human has decided to leave is recorded in a later turn,
    #     one line per breaking header, naming it exactly:
    #       Numbering break acknowledged: [Role] \u2014 Turn N | YYYY-MM-DD
    #     (with the em dash, as in the turn header). A break is accepted only when such a
    #     line names its role, number and date and comes after the header, outside a code
    #     fence, so it cannot be written in advance, point at the wrong turn or be quoted
    #     by accident. Without it, a reuse the human chose to keep would stay an error on
    #     every run for good. See turn-protocol.md section 1. ---
    $ackMatches = [regex]::Matches($scanText, "(?m)^Numbering break acknowledged: \[([^\]]+)\] \u2014 Turn (\d+) \| ($dateFieldPattern)\s*`$")

    for ($i = 0; $i -lt $turnMatches.Count; $i++) {
        $m = $turnMatches[$i]
        $role = $m.Groups[1].Value
        $turnNum = [int]$m.Groups[2].Value

        # --- A skipped number and a reused one are different failures, and only one of
        #     them can ever be fixed. Renumbering a committed turn would edit a prior
        #     turn, which the append-only rule forbids outright -- so a session that
        #     miscounts leaves a finding nobody can clear, and a permanent error trains
        #     a reader to ignore errors, including the ones that matter. A gap costs
        #     nothing: no turn is missing (deletion is caught separately, and stays an
        #     error) and every reference still resolves to exactly one turn. A repeated
        #     or backwards number does break something real -- it makes "Turn 79"
        #     ambiguous and defeats the guarantee that stops two concurrent sessions
        #     colliding. So: gap warns, reuse errors. See turn-protocol.md section 1. ---
        $acknowledged = $false
        foreach ($ack in $ackMatches) {
            if ($ack.Index -gt $m.Index -and $ack.Groups[1].Value -eq $role -and [int]$ack.Groups[2].Value -eq $turnNum -and $ack.Groups[3].Value -eq $m.Groups[3].Value) { $acknowledged = $true; break }
        }
        if ($acknowledged) {
            # Recorded by the human's decision; numbering continues from this header.
        } elseif ($turnNum -gt $expectedNext) {
            $skippedDescription = if (($turnNum - $expectedNext) -eq 1) { "Turn $expectedNext" } else { "Turns $expectedNext-$($turnNum - 1)" }
            $gapLead = if ($expectedNext -eq 1) { "the log starts at Turn $turnNum" } else { "Turn $turnNum follows Turn $($expectedNext - 1)" }
            Add-ValidationWarning "'$($projectDir.Name)/session-log.md': $gapLead, skipping $skippedDescription. If that turn is already committed the gap is permanent -- renumbering it would edit a prior turn. Note the skip in your next turn, keep counting forward, and never reuse the number (turn-protocol.md section 1)"
        } elseif ($turnNum -lt $expectedNext) {
            Add-ValidationError "'$($projectDir.Name)/session-log.md': Turn $turnNum is reused or out of order -- expected Turn $expectedNext. Unlike a skipped number this must be fixed before committing: a repeated number makes every later reference to it ambiguous. If it is already committed, raise it with the human; if the human leaves it, a later turn acknowledges it (turn-protocol.md section 1)"
        }
        $expectedNext = $turnNum + 1

        if ($role.ToUpper() -ne 'HUMAN') {
            $turnEnd = if ($i -lt $turnMatches.Count - 1) { $turnMatches[$i + 1].Index } else { $scanText.Length }
            $turnBody = $scanText.Substring($m.Index, $turnEnd - $m.Index)

            $statusMatch = [regex]::Match($turnBody, '(?m)^STATUS:.*$')
            if (-not $statusMatch.Success) {
                Add-ValidationError "'$($projectDir.Name)/session-log.md': Turn $turnNum ([$role]) has no STATUS: line (turn-protocol.md section 1 requires one on every non-HUMAN turn)"
            } else {
                $statusLine = $statusMatch.Value.Trim()
                $recognized = $false
                foreach ($sig in $knownStatusSignals) {
                    if ($statusLine.StartsWith($sig)) { $recognized = $true; break }
                }
                if (-not $recognized) {
                    Add-ValidationWarning "'$($projectDir.Name)/session-log.md': Turn $turnNum ([$role]) has an unrecognized STATUS signal: '$statusLine' -- confirm this is an intentional project-specific phase signal (project-types.md), not a typo"
                }
                if ($statusLine -eq 'STATUS: BLOCKED') {
                    if ($turnBody -notmatch '(?m)^Reason:' -or $turnBody -notmatch '(?m)^Need:' -or $turnBody -notmatch '(?m)^Suggested contact:') {
                        Add-ValidationError "'$($projectDir.Name)/session-log.md': Turn $turnNum's STATUS: BLOCKED is missing one of Reason:/Need:/Suggested contact: (turn-protocol.md section 3)"
                    }
                }
            }
        }
    }

    if ($isGitRepo) {
        $relPath = ("projects/{0}/session-log.md" -f $projectDir.Name)
        $oldContent = Get-GitHeadContent -RelativePath $relPath
        if ($null -ne $oldContent) {
            $oldLines = $oldContent -split "`r?`n"
            $newLines = $rawContent -split "`r?`n"
            if (-not (Test-LinesAppendOnly -OldLines $oldLines -NewLines $newLines)) {
                Add-ValidationError "'$($projectDir.Name)/session-log.md' has changed content that existed at the last commit -- session-log.md is append-only, never edit or remove a prior turn (operating-principles.md section 2)"
            }
        }
    }
}

# --- Retirement: domain Status consistency (description.md vs knowledge.md vs
#     index.md's Status column). See MarkdownConventions.md section 1 and
#     knowledge/domains/index.md section Retiring a Domain. Only the Retired/
#     not-Retired distinction is compared -- the three non-retired values
#     (Draft, Review Pending, Production) are legitimately independent of
#     each other and not what this check is for. ---
$indexDomainStatus = @{}
$indexDomainLastUpdated = @{}
$indexPath = Join-Path $domainsPath "index.md"
if (Test-Path $indexPath) {
    $indexText = Remove-CodeFences -Text (Get-Content -Path $indexPath -Raw -Encoding UTF8)
    foreach ($line in ($indexText -split "`r?`n")) {
        $trimmed = $line.Trim()
        if (-not $trimmed.StartsWith("|")) { continue }
        $cells = $trimmed.Trim('|') -split '\|' | ForEach-Object { $_.Trim() }
        if ($cells.Count -lt 3) { continue }
        $slugMatch = [regex]::Match($cells[1], 'knowledge/domains/([a-zA-Z0-9_-]+)/?')
        if (-not $slugMatch.Success) { continue }
        $indexDomainStatus[$slugMatch.Groups[1].Value] = $cells[2]
        if ($cells.Count -gt 4) {
            $indexDateMatch = [regex]::Match($cells[4], '\d{4}-\d{2}-\d{2}')
            if ($indexDateMatch.Success) {
                $indexDomainLastUpdated[$slugMatch.Groups[1].Value] = $indexDateMatch.Value
            }
        }
    }
}

foreach ($domainDir in $domainDirs) {
    $descPath = Join-Path $domainDir.FullName "description.md"
    $knowledgeFilePath = Join-Path $domainDir.FullName "knowledge.md"
    $descStatus = $null
    $knowledgeStatus = $null
    if (Test-Path $descPath) { $descStatus = Get-HeaderStatus -Text (Get-Content -Path $descPath -Raw -Encoding UTF8) }
    if (Test-Path $knowledgeFilePath) { $knowledgeStatus = Get-HeaderStatus -Text (Get-Content -Path $knowledgeFilePath -Raw -Encoding UTF8) }

    $descRetired = ($descStatus -eq "Retired")
    $knowledgeRetired = ($knowledgeStatus -eq "Retired")
    if ($descStatus -and $knowledgeStatus -and ($descRetired -ne $knowledgeRetired)) {
        Add-ValidationWarning "Domain '$($domainDir.Name)': description.md status is '$descStatus' but knowledge.md status is '$knowledgeStatus' -- retirement status should match across both files"
    }

    if ($indexDomainStatus.ContainsKey($domainDir.Name)) {
        $indexStatus = $indexDomainStatus[$domainDir.Name]
        $indexRetired = ($indexStatus -eq "Retired")
        $filesRetired = $descRetired -or $knowledgeRetired
        if ($indexRetired -and -not $filesRetired) {
            Add-ValidationWarning "Domain '$($domainDir.Name)': index.md lists Status 'Retired' but description.md/knowledge.md do not -- update the files or revert the index"
        } elseif ($filesRetired -and -not $indexRetired) {
            Add-ValidationWarning "Domain '$($domainDir.Name)': description.md/knowledge.md status is 'Retired' but index.md still lists Status '$indexStatus' -- update the index"
        }
    }

    # --- Last Updated staleness: index.md's own instruction (section Registered
    #     Domains) says to update this column whenever description.md or
    #     knowledge.md changes materially, but nothing checked it -- a
    #     domain's own files could get edited (and their header dates
    #     bumped) every month without the separate index row ever being
    #     touched. Warning, not error: a small lag between an edit and the
    #     next validate run can be normal. ---
    $descDate = $null
    $knowledgeDate = $null
    if (Test-Path $descPath) { $descDate = Get-HeaderDate -Text (Get-Content -Path $descPath -Raw -Encoding UTF8) }
    if (Test-Path $knowledgeFilePath) { $knowledgeDate = Get-HeaderDate -Text (Get-Content -Path $knowledgeFilePath -Raw -Encoding UTF8) }
    $latestFileDate = @($descDate, $knowledgeDate) | Where-Object { $_ } | Sort-Object -Descending | Select-Object -First 1

    if ($latestFileDate -and $indexDomainLastUpdated.ContainsKey($domainDir.Name)) {
        $indexDate = $indexDomainLastUpdated[$domainDir.Name]
        if ($latestFileDate -gt $indexDate) {
            Add-ValidationWarning "Domain '$($domainDir.Name)': description.md/knowledge.md was last touched $latestFileDate but index.md's Last Updated column still says $indexDate -- update the index row (knowledge/domains/index.md section Registered Domains)"
        }
    }
}

# --- knowledge/domains/*/sources/ -- evidentiary source manifests ---
# See knowledge/domains/authoring-guidelines.md section 9.1.
function Get-ManifestTableFirstColumn {
    param([string]$Text)
    $values = @()
    $inFileTable = $false
    foreach ($line in ($Text -split "`r?`n")) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^\|\s*File\s*\|') {
            $inFileTable = $true
            continue
        }
        if (-not $inFileTable) { continue }
        if (-not $trimmed.StartsWith("|")) {
            $inFileTable = $false
            continue
        }
        $cells = $trimmed.Trim('|') -split '\|' | ForEach-Object { $_.Trim() }
        if ($cells.Count -eq 0) { continue }
        $first = $cells[0]
        if ($first -eq "" -or $first -match '^-+$') { continue }
        $values += $first
    }
    return $values
}

foreach ($domainDir in $domainDirs) {
    $sourcesPath = Join-Path $domainDir.FullName "sources"
    if (-not (Test-Path $sourcesPath)) { continue }

    $manifestPath = Join-Path $sourcesPath "manifest.md"
    if (-not (Test-Path $manifestPath)) {
        Add-ValidationError "Domain '$($domainDir.Name)' has a sources/ folder but no sources/manifest.md"
        continue
    }

    $manifestText = Remove-CodeFences -Text (Get-Content -Path $manifestPath -Raw -Encoding UTF8)
    $manifestFiles = Get-ManifestTableFirstColumn -Text $manifestText

    $actualFiles = Get-ChildItem -Path $sourcesPath -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne "manifest.md" } |
        Select-Object -ExpandProperty Name

    foreach ($mf in $manifestFiles) {
        if ($actualFiles -notcontains $mf) {
            Add-ValidationError "'$($domainDir.Name)/sources/manifest.md' lists '$mf' but that file does not exist in sources/"
        }
    }
    foreach ($af in $actualFiles) {
        if ($manifestFiles -notcontains $af) {
            Add-ValidationWarning "'$($domainDir.Name)/sources/$af' exists but is not listed in manifest.md (orphan source file)"
        }
    }
}

# --- library/ -- reference-work registry vs. stored files. Stored files
#     live directly in library/, alongside reference-index.md itself --
#     no separate subfolder, since the cornerstone bar (authoring-
#     guidelines.md section 9.3) already keeps this folder small by design. ---
# See knowledge/domains/authoring-guidelines.md section 9.2-9.3.
$refIndexPath = Join-Path $libraryPath "reference-index.md"
$storedLocations = @()

if (Test-Path $refIndexPath) {
    $refText = Remove-CodeFences -Text (Get-Content -Path $refIndexPath -Raw -Encoding UTF8)
    $entryBlocks = [regex]::Split($refText, '(?m)^## ')

    foreach ($block in $entryBlocks) {
        if ($block.Trim() -eq "") { continue }
        $slugLine = ($block -split "`r?`n")[0].Trim()
        if ($slugLine -eq "") { continue }

        $storedMatch = [regex]::Match($block, '(?mi)^\s*-\s*\*\*Stored:\*\*\s*(yes|no)')
        if (-not $storedMatch.Success) { continue }

        if ($storedMatch.Groups[1].Value.ToLower() -eq "yes") {
            $locationMatch = [regex]::Match($block, '(?m)^\s*-\s*\*\*Location:\*\*\s*(\S+)')
            if (-not $locationMatch.Success) {
                Add-ValidationError "library/reference-index.md entry '$slugLine' is Stored: yes but has no Location field"
                continue
            }
            $location = $locationMatch.Groups[1].Value
            $storedLocations += $location
            $fullPath = Join-Path $repoRoot $location
            if (-not (Test-Path $fullPath)) {
                Add-ValidationError "library/reference-index.md entry '$slugLine' points Location at '$location', which does not exist"
            }
        }
    }

    $actualLibraryFiles = Get-ChildItem -Path $libraryPath -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne "reference-index.md" -and $_.Name -notlike "*-manifest.md" } |
        ForEach-Object { "library/$($_.Name)" }

    foreach ($f in $actualLibraryFiles) {
        if ($storedLocations -notcontains $f) {
            Add-ValidationWarning "'$f' exists in library/ but no reference-index.md entry claims it via Location (orphan reference-work file)"
        }
    }
} elseif ((Test-Path $libraryPath) -and (Get-ChildItem -Path $libraryPath -File -ErrorAction SilentlyContinue).Count -gt 0) {
    Add-ValidationError "library/ has files but library/reference-index.md is missing"
}

# --- Referential integrity: links from domain files into sources/ or library/reference-index.md ---
$refIndexHeadings = @()
if (Test-Path $refIndexPath) {
    $refText = Remove-CodeFences -Text (Get-Content -Path $refIndexPath -Raw -Encoding UTF8)
    $refIndexHeadings = [regex]::Matches($refText, '(?m)^## (.+)$') | ForEach-Object { $_.Groups[1].Value.Trim() }
}

foreach ($domainDir in $domainDirs) {
    foreach ($fileName in @("knowledge.md", "description.md")) {
        $filePath = Join-Path $domainDir.FullName $fileName
        if (-not (Test-Path $filePath)) { continue }
        $text = Remove-CodeFences -Text (Get-Content -Path $filePath -Raw -Encoding UTF8)

        $linkMatches = [regex]::Matches($text, '\]\(([^)]+)\)')
        foreach ($m in $linkMatches) {
            $target = $m.Groups[1].Value
            $anchor = $null
            if ($target -match '^(.*?)(#[^#]*)$') {
                $target = $Matches[1]
                $anchor = $Matches[2]
            }
            if ($target -notmatch '^(sources/|(\.\./){3}library/)') { continue }

            $resolvedPath = [System.IO.Path]::GetFullPath((Join-Path $domainDir.FullName $target))
            if (-not (Test-Path $resolvedPath)) {
                Add-ValidationError "'$($domainDir.Name)/$fileName' links to '$target', which does not resolve to a real file"
                continue
            }
            if ($anchor -and $target -like "*reference-index.md") {
                $slug = $anchor.TrimStart('#')
                if ($refIndexHeadings -notcontains $slug) {
                    Add-ValidationWarning "'$($domainDir.Name)/$fileName' links to reference-index.md#$slug, which has no matching '## $slug' heading"
                }
            }
        }
    }
}

# --- Cross-domain reference reciprocity (warning only) ---
# See knowledge/domains/authoring-guidelines.md section 5 and section 8. Ground truth is
# the actual links inside each domain's own files, not index.md's prose
# References column -- that column is a human-authored summary and could
# itself drift from the real links.
#
# A one-directional link near "does NOT cover" phrasing is a genuine
# scope-exclusion pointer (authoring-guidelines.md section 5) -- permanently
# one-way by design, not drift. Recognizing that pattern and wording its
# warning differently is what actually fixes the reviewer toil: without
# it, every one-directional warning looks identical, and the only way to
# tell a confirmed-fine exclusion pointer from a real broken reference is
# to re-open both domains' content and check by hand, every single pass.
# Still reported either way -- never fully suppressed, since the pattern
# match is a heuristic, not a proof of intent -- just distinguishable at a
# glance.
$domainNames = $domainDirs | ForEach-Object { $_.Name }
$domainLinkMap = @{}

foreach ($domainDir in $domainDirs) {
    $linked = @{}
    foreach ($fileName in @("description.md", "knowledge.md")) {
        $filePath = Join-Path $domainDir.FullName $fileName
        if (-not (Test-Path $filePath)) { continue }
        $text = Remove-CodeFences -Text (Get-Content -Path $filePath -Raw -Encoding UTF8)

        $siblingMatches = [regex]::Matches($text, '\]\(\.\./([a-zA-Z0-9_-]+)/')
        foreach ($m in $siblingMatches) {
            $target = $m.Groups[1].Value
            if ($target -eq $domainDir.Name -or -not ($domainNames -contains $target)) { continue }

            $windowStart = [Math]::Max(0, $m.Index - 400)
            $window = $text.Substring($windowStart, $m.Index - $windowStart)
            $isExclusion = [bool]($window -match '(?i)does\s+not\s+cover')

            if (-not $linked.ContainsKey($target)) {
                $linked[$target] = $isExclusion
            } elseif ($isExclusion) {
                $linked[$target] = $true
            }
        }
    }
    $domainLinkMap[$domainDir.Name] = $linked
}

foreach ($from in $domainLinkMap.Keys) {
    foreach ($to in $domainLinkMap[$from].Keys) {
        $backLinked = $domainLinkMap.ContainsKey($to) -and $domainLinkMap[$to].ContainsKey($from)
        if (-not $backLinked) {
            if ($domainLinkMap[$from][$to]) {
                Add-ValidationWarning "'$from' links to '$to' near 'does NOT cover' phrasing, with no link back (likely a permanent scope-exclusion pointer, not drift -- see authoring-guidelines.md section 5; only re-check if '$to''s actual scope changed)"
            } else {
                Add-ValidationWarning "'$from' links to '$to', but '$to' does not link back to '$from' (one-directional cross-reference -- confirm this is intentional, see authoring-guidelines.md section 5)"
            }
        }
    }
}

# --- Retirement: a Retired project should not still have a live routing row
#     in ROUTING.md Step 2 -- see ROUTING.md's Retirement note under Step 2. ---
$routingPath = Join-Path $repoRoot "ROUTING.md"
$step2ProjectNames = @()
if (Test-Path $routingPath) {
    $routingText = Get-Content -Path $routingPath -Raw -Encoding UTF8
    $step2Match = [regex]::Match($routingText, '(?s)### Step 2.*?(?=### Step 3)')
    if ($step2Match.Success) {
        $step2Text = Remove-CodeFences -Text $step2Match.Value
        foreach ($line in ($step2Text -split "`r?`n")) {
            $trimmed = $line.Trim()
            if (-not $trimmed.StartsWith("|")) { continue }
            $cells = $trimmed.Trim('|') -split '\|' | ForEach-Object { $_.Trim() }
            if ($cells.Count -lt 2) { continue }
            $projectCell = $cells[1]
            if ($projectCell -eq "" -or $projectCell -eq "Project" -or $projectCell -match '^-+$') { continue }
            $step2ProjectNames += ($projectCell.ToLower() -replace '\s+', '-')
        }
    }
}

# "Garden Project Phase 2" in a routing row and "garden-project-phase2" as a folder are
# the same project: compare with everything but letters and digits stripped from both.
function Get-NormalizedProjectName {
    param([string]$Value)
    return ($Value.ToLower() -replace '[^a-z0-9]', '')
}
$step2Normalized = @($step2ProjectNames | ForEach-Object { Get-NormalizedProjectName $_ })

foreach ($name in $retiredProjects) {
    if ($step2Normalized -contains (Get-NormalizedProjectName $name)) {
        Add-ValidationWarning "Project '$name' is marked Retired but still has a routing row in ROUTING.md Step 2 -- remove the row so new work isn't routed there"
    }
}

# --- The other direction: an Active project must be reachable. Opening a project is a
#     multi-step manual process (ROUTING.md Quick Task Guide) and its last steps, the
#     routing row and, where a fork keeps one, the README.md Projects row, have no other
#     backstop: a fork lost a routing row three times and a README row once, each found
#     only by a hand audit. The README direction runs only when README.md has a table
#     naming project folders, since the template's own README has none. ---
$readmeProjectNames = @()
$readmePath = Join-Path $repoRoot "README.md"
if (Test-Path $readmePath) {
    $readmeText = Remove-CodeFences -Text (Get-Content -Path $readmePath -Raw -Encoding UTF8)
    foreach ($readmeLine in ($readmeText -split "`r?`n")) {
        if (-not $readmeLine.Trim().StartsWith("|")) { continue }
        foreach ($rm in [regex]::Matches($readmeLine, '`projects/([a-zA-Z0-9_-]+)/`')) {
            if ($rm.Groups[1].Value -eq "_template") { continue }
            $readmeProjectNames += (Get-NormalizedProjectName $rm.Groups[1].Value)
        }
    }
}
foreach ($name in $activeProjects) {
    $normalized = Get-NormalizedProjectName $name
    if ($step2Normalized -notcontains $normalized) {
        Add-ValidationWarning "Project '$name' is Active but has no routing row in ROUTING.md Step 2 -- a request about it will not route there"
    }
    if ($readmeProjectNames.Count -gt 0 -and $readmeProjectNames -notcontains $normalized) {
        Add-ValidationWarning "Project '$name' is Active but has no row in README.md's Projects table"
    }
}

# --- Checkbox state agrees with where an item sits (MarkdownConventions.md section 10).
#     The checkbox is the only fast signal of what is outstanding. Top-level items only:
#     a ticked sub-step under an open parent is progress, not a misplaced item. Under
#     "## Open" a ticked item may stay inside a "###" group of related items while the
#     group still has open ones; a ticked item in no group, or a group whose items are
#     all ticked, belongs under "## Done". Retired projects are archive and skipped. ---
foreach ($projectDir in $projectDirs) {
    if ($retiredProjects -contains $projectDir.Name) { continue }
    $todoPath = Join-Path $projectDir.FullName "TODO.md"
    if (-not (Test-Path $todoPath)) { continue }
    # Fenced blocks are blanked rather than removed, so reported line numbers stay right.
    $todoLines = [regex]::Replace((Get-Content -Path $todoPath -Raw -Encoding UTF8), '(?s)```.*?```', { param($fence) $fence.Value -replace '[^\n]', '' }) -split "`r?`n"
    $section = ""
    $group = $null
    $groupOpen = 0
    $groupTicked = 0
    $lineNo = 0
    $closeGroup = {
        if ($section -eq "Open" -and $group -and $groupTicked -gt 0 -and $groupOpen -eq 0) {
            Add-ValidationWarning "'$($projectDir.Name)/TODO.md': every item under '### $group' is ticked -- move them to '## Done', one line each (MarkdownConventions.md section 10)"
        }
    }
    foreach ($line in $todoLines) {
        $lineNo++
        $h2 = [regex]::Match($line, '^## (.+?)\s*$')
        $h3 = [regex]::Match($line, '^### (.+?)\s*$')
        if ($h2.Success) { & $closeGroup; $section = $h2.Groups[1].Value; $group = $null; $groupOpen = 0; $groupTicked = 0; continue }
        if ($h3.Success) { & $closeGroup; $group = $h3.Groups[1].Value; $groupOpen = 0; $groupTicked = 0; continue }
        if ($line -match '^- \[x\]') {
            if ($section -eq "Open") {
                $groupTicked++
                if (-not $group) {
                    Add-ValidationWarning "'$($projectDir.Name)/TODO.md' line ${lineNo}: a ticked item under '## Open' in no group -- move it to '## Done' (MarkdownConventions.md section 10)"
                }
            }
        } elseif ($line -match '^- \[ \]') {
            $groupOpen++
            if ($section -eq "Done") {
                Add-ValidationWarning "'$($projectDir.Name)/TODO.md' line ${lineNo}: an unticked item under '## Done'"
            }
        }
    }
    & $closeGroup
}

# --- Knowledge-update flags waiting for review (operating-principles.md section 5).
#     A flag sits wherever it was raised and nothing gathers flags, so one can wait for
#     weeks while the knowledge file keeps stating the wrong thing: in a fork, a
#     verified flag waited four weeks unseen. Lists each flag found in a project TODO.md
#     outside "## Done", with its Raised: date, and warns past 14 days. Scans the raw
#     text, because the flag is normally written inside a code fence, and counts only a
#     line that is the tag alone, so a mention of the tag in prose is not a flag. ---
$knowledgeFlagMaxAgeDays = 14
foreach ($projectDir in $projectDirs) {
    if ($retiredProjects -contains $projectDir.Name) { continue }
    $todoPath = Join-Path $projectDir.FullName "TODO.md"
    if (-not (Test-Path $todoPath)) { continue }
    $todoLines = (Get-Content -Path $todoPath -Raw -Encoding UTF8) -split "`r?`n"
    $section = ""
    for ($li = 0; $li -lt $todoLines.Count; $li++) {
        $h2 = [regex]::Match($todoLines[$li], '^## (.+?)\s*$')
        if ($h2.Success) { $section = $h2.Groups[1].Value; continue }
        if ($section -eq "Done" -or $section -match 'Version History') { continue }
        if ($todoLines[$li] -notmatch '^\s*\[FLAG FOR KNOWLEDGE UPDATE\]\s*$') { continue }
        $raised = $null
        for ($lj = $li + 1; $lj -lt [Math]::Min($li + 8, $todoLines.Count); $lj++) {
            $rd = [regex]::Match($todoLines[$lj], '^\s*Raised:\s*(\d{4}-\d{2}-\d{2})')
            if ($rd.Success) { $raised = $rd.Groups[1].Value; break }
        }
        $where = "'$($projectDir.Name)/TODO.md' line $($li + 1)"
        if (-not $raised) {
            Write-Host "Knowledge flag waiting: $where (no Raised: date, so its age is unknown)"
            continue
        }
        $ageDays = ($today - [datetime]::ParseExact($raised, 'yyyy-MM-dd', $null)).Days
        if ($ageDays -gt $knowledgeFlagMaxAgeDays) {
            Add-ValidationWarning "${where}: a knowledge-update flag raised $raised has waited $ageDays days for the human's review (operating-principles.md section 5)"
        } else {
            Write-Host "Knowledge flag waiting: $where (raised $raised, $ageDays days ago)"
        }
    }
}

# --- Section references resolve. A "section N" reference written with the section
#     sign is prose, not a link, so nothing else verifies it; in a fork's health check
#     six of 42 findings were broken section references while every markdown link
#     resolved. Warning only, and conservative: code fences and everything from the
#     Version History heading on are skipped; the target is the last known file or
#     domain name in the 140 characters before the reference, else the file itself (a
#     description.md's own references go to its knowledge.md); and a decimal reference
#     into a file with no numbered subsections is taken as a citation of an outside
#     document. \u00A7 is the section sign, escaped to keep this file pure ASCII. ---
$sectionRefTargets = @{
    'markdownconventions.md'  = (Join-Path $repoRoot "MarkdownConventions.md")
    'architecture.md'         = (Join-Path $repoRoot "Architecture.md")
    'authoring-guidelines.md' = (Join-Path $domainsPath "authoring-guidelines.md")
}
foreach ($flowFile in (Get-ChildItem -Path $flowPath -Filter "*.md" -File -ErrorAction SilentlyContinue)) {
    $sectionRefTargets[$flowFile.Name.ToLower()] = $flowFile.FullName
}
foreach ($domainDir in $domainDirs) {
    $sectionRefTargets[$domainDir.Name.ToLower()] = (Join-Path $domainDir.FullName "knowledge.md")
}
$sectionNumberCache = @{}
function Get-SectionNumbers {
    param([string]$Path)
    if ($sectionNumberCache.ContainsKey($Path)) { return $sectionNumberCache[$Path] }
    $result = @()
    if (Test-Path $Path) {
        foreach ($sm in [regex]::Matches((Get-Content -Path $Path -Raw -Encoding UTF8), '(?m)^#{2,3}\s+(\d+(?:\.\d+)*)\.?\s')) {
            $result += $sm.Groups[1].Value.TrimEnd('.')
        }
    }
    $sectionNumberCache[$Path] = $result
    return $result
}
$sectionRefFiles = @()
$sectionRefFiles += Get-ChildItem -Path $domainsPath -Recurse -Filter "*.md" -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '[\\/]sources[\\/]' -and $_.FullName -notmatch '[\\/]_template[\\/]' }
$sectionRefFiles += Get-ChildItem -Path $flowPath -Filter "*.md" -File -ErrorAction SilentlyContinue
$sectionRefFiles += Get-Item -Path (Join-Path $repoRoot "MarkdownConventions.md"), (Join-Path $repoRoot "Architecture.md"), (Join-Path $repoRoot "ROUTING.md") -ErrorAction SilentlyContinue
foreach ($src in $sectionRefFiles) {
    $srcRel = Get-RepoRelativePath -FullPath $src.FullName
    $body = ((Remove-CodeFences -Text (Get-Content -Path $src.FullName -Raw -Encoding UTF8)) -split '(?m)^## (?:\d+\.\s*)?Version History')[0]
    foreach ($line in ($body -split "`r?`n")) {
        foreach ($rm in [regex]::Matches($line, '\u00A7(\d+(?:\.\d+)*)')) {
            $start = [Math]::Max(0, $rm.Index - 140)
            $before = $line.Substring($start, $rm.Index - $start).ToLower()
            $targetKey = $null
            $targetPos = -1
            foreach ($key in $sectionRefTargets.Keys) {
                $pos = $before.LastIndexOf($key)
                if ($pos -gt $targetPos) { $targetPos = $pos; $targetKey = $key }
            }
            if ($null -eq $targetKey -and $before -match 'knowledge\.md') { continue }
            # A table row with no file named before the reference is usually a column of
            # section numbers in the document a heading above the table names (as in
            # convention-enforcement.md), which this line-based check cannot see.
            if ($null -eq $targetKey -and $line.TrimStart().StartsWith('|')) { continue }
            if ($targetKey) {
                $targetPath = $sectionRefTargets[$targetKey]
            } elseif ($src.Name -eq "description.md") {
                $targetPath = Join-Path $src.DirectoryName "knowledge.md"
            } else {
                $targetPath = $src.FullName
            }
            $nums = @(Get-SectionNumbers -Path $targetPath)
            if ($nums.Count -eq 0) { continue }
            $ref = $rm.Groups[1].Value
            if ($ref.Contains('.') -and -not ($nums | Where-Object { $_.Contains('.') })) { continue }
            if ($nums -notcontains $ref) {
                Add-ValidationWarning "'$srcRel': section $ref does not resolve to a numbered section in '$(Get-RepoRelativePath -FullPath $targetPath)'"
            }
        }
    }
}

# --- Version History discipline (every file that has one): header Version
#     must match the latest row, and old rows must never be edited or
#     removed compared to the last commit -- only appended to. See
#     MarkdownConventions.md section 2. Code-fenced examples (e.g. the format
#     sample inside MarkdownConventions.md itself, which literally contains
#     a "## Version History" heading in a fence) are stripped first so
#     they're never mistaken for a real section. The heading match allows
#     an optional numeric prefix ("## Version History" or "## 10. Version
#     History") -- MarkdownConventions.md numbers its own final section,
#     and a match without the prefix would silently skip that file. ---
function Get-HeaderVersion {
    param([string]$Text)
    $m = [regex]::Match($Text, '(?m)^Version\s+([\d.]+)\s*\|')
    if ($m.Success) { return $m.Groups[1].Value }
    return $null
}

function Get-VersionHistoryRows {
    param([string]$Text)
    $rows = @()
    $m = [regex]::Match($Text, '(?ms)^## (?:\d+\.\s*)?Version History\s*\r?\n(.*?)(?:\r?\n---|\z)')
    if (-not $m.Success) { return $rows }
    foreach ($line in ($m.Groups[1].Value -split "`r?`n")) {
        $trimmed = $line.Trim()
        if (-not $trimmed.StartsWith("|")) { continue }
        $cells = $trimmed.Trim('|') -split '\|' | ForEach-Object { $_.Trim() }
        if ($cells.Count -eq 0) { continue }
        $first = $cells[0]
        if ($first -eq "" -or $first -eq "Version" -or $first -match '^-+$') { continue }
        $rows += $trimmed
    }
    return $rows
}

$allMdFiles = Get-ChildItem -Path $repoRoot -Recurse -Filter "*.md" -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '[\\/]temp[\\/]' -and $_.FullName -notmatch '[\\/]\.git[\\/]' }

# --- Version History archival. MarkdownConventions.md section 2 permits rows to be
#     MOVED verbatim into a paired <basename>-history.md, never deleted. The
#     append-only rule is unchanged by this: what must stay append-only is the
#     archive and the live table read together, so nothing is lost, only
#     redistributed. These two helpers let the check below verify that. ---
function Get-PairedArchivePath {
    param([string]$FullPath)
    $archiveDir = Split-Path -Parent $FullPath
    $archiveBase = [System.IO.Path]::GetFileNameWithoutExtension($FullPath)
    return (Join-Path $archiveDir "$archiveBase-history.md")
}

function Get-CombinedHistoryRows {
    param([string]$LiveText, [string]$ArchiveText)
    $combined = @()
    if ($ArchiveText) { $combined += @(Get-VersionHistoryRows -Text (Remove-CodeFences -Text $ArchiveText)) }
    if ($LiveText) { $combined += @(Get-VersionHistoryRows -Text (Remove-CodeFences -Text $LiveText)) }
    return $combined
}

# Which files MarkdownConventions.md section 2's "Required in every file" actually
# means. Project-layer files are the deliberate exception and always have
# been: session-log.md is append-only and versioned by turn number, TODO.md
# is a live task list, and neither has ever carried a Version History table
# in this template or any fork of it. .github/copilot-instructions.md, CLAUDE.md
# and AGENTS.md are entry points, and incoming/ is a transient landing zone. Everything
# else -- the four root documents, all of knowledge/, all of library/ --
# carries one. Scoping the check this way is what lets a missing section be
# an actionable warning rather than noise; see section 2, which now names this
# scope so the rule and the check say the same thing.
function Test-RequiresVersionHistory {
    param([string]$RelativePath)
    if ($RelativePath -match '^projects/') { return $false }
    if ($RelativePath -match '^incoming/') { return $false }
    if ($RelativePath -in @('.github/copilot-instructions.md', 'CLAUDE.md', 'AGENTS.md')) { return $false }
    if ($RelativePath -match '^(knowledge|library)/') { return $true }
    return ($RelativePath -in @('README.md', 'ROUTING.md', 'Architecture.md', 'MarkdownConventions.md'))
}

foreach ($mdFile in $allMdFiles) {
    $rawText = Get-Content -Path $mdFile.FullName -Raw -Encoding UTF8
    $scanText = Remove-CodeFences -Text $rawText
    $relPath = Get-RepoRelativePath -FullPath $mdFile.FullName

    if ($scanText -notmatch '(?m)^## (?:\d+\.\s*)?Version History\s*$') {
        # A file with no Version History section is not skipped: otherwise the one
        # rule MarkdownConventions.md section 2 states most plainly would be the one
        # rule nothing enforced, with a file omitting the section passing silently
        # while a file that had one was checked closely.
        if (Test-RequiresVersionHistory -RelativePath $relPath) {
            Add-ValidationWarning "'$relPath' has no '## Version History' section -- required in every knowledge, library, and root document (MarkdownConventions.md section 2)"
        }
        continue
    }

    $headerVersion = Get-HeaderVersion -Text $scanText
    $rows = @(Get-VersionHistoryRows -Text $scanText)

    if ($headerVersion -and $rows.Count -gt 0) {
        $lastRowCells = $rows[-1].Trim('|') -split '\|' | ForEach-Object { $_.Trim() }
        $lastRowVersion = $lastRowCells[0]
        if ($lastRowVersion -ne $headerVersion) {
            Add-ValidationWarning "'$relPath': header Version is '$headerVersion' but the latest Version History row is '$lastRowVersion' -- a version bump was likely forgotten"
        }
    }

    # --- Version History size, for the few files nearly every session loads
    #     (MarkdownConventions.md section 2, Version History archival). Their
    #     changelog is paid for on every load and tells a session nothing about how
    #     to behave. Size, not rows, is the trigger: twenty prose rows can still run
    #     past 10,000 characters. One warning per file, naming the remedy; moving
    #     rows to the paired archive clears it. Long rows are counted only inside
    #     that warning, so the row guidance never fires on its own. ---
    if (@('ROUTING.md', 'knowledge/domains/index.md', 'knowledge/flow/operating-principles.md', 'knowledge/flow/turn-protocol.md') -contains $relPath) {
        $historyMatch = [regex]::Match($rawText, '(?ms)^## (?:\d+\.\s*)?Version History[^\n]*\n.*?(?=^## |\z)')
        if ($historyMatch.Success -and $rawText.Length -gt 0) {
            $historyChars = $historyMatch.Value.Length
            $historyShare = [math]::Round(100 * $historyChars / $rawText.Length)
            if ($historyChars -gt 6000 -or ($historyShare -gt 25 -and $historyChars -gt 2000)) {
                $longRows = @($rows | Where-Object { $_.Length -gt 300 }).Count
                $longNote = if ($longRows -gt 0) { " $longRows of its $($rows.Count) rows are over 300 characters; keep new rows to one short sentence." } else { "" }
                Add-ValidationWarning ("'$relPath': its Version History is $historyChars characters, $historyShare% of a file nearly every session loads. Move the oldest rows verbatim into the paired archive, $([System.IO.Path]::GetFileNameWithoutExtension($relPath))-history.md, until it is under 6,000 characters and 25% (MarkdownConventions.md section 2).$longNote")
            }
        }
    }

    # --- Dates that have not happened yet. A session has no reliable sense of the
    #     current date unless something tells it (see sync-check.ps1), and the header
    #     line and Version History rows are permanent append-only records -- a wrong
    #     date written into one is not correctable later without breaking the
    #     append-only rule. Every other date check in this file compares repo dates
    #     against each other, so a date in the future is invisible to all of them. ---
    $headerDate = Get-HeaderDate -Text $scanText
    if ($headerDate) {
        $parsedHeaderDate = [datetime]::MinValue
        if ([datetime]::TryParseExact($headerDate, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsedHeaderDate) -and $parsedHeaderDate -gt $today) {
            Add-ValidationWarning "'$relPath': header date is $headerDate, which is in the future -- check the session's idea of today's date before this lands in a permanent record"
        }
    }
    foreach ($row in $rows) {
        $rowDateMatch = [regex]::Match($row, '\b(\d{4}-\d{2}-\d{2})\b')
        if (-not $rowDateMatch.Success) { continue }
        $parsedRowDate = [datetime]::MinValue
        if ([datetime]::TryParseExact($rowDateMatch.Groups[1].Value, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsedRowDate) -and $parsedRowDate -gt $today) {
            Add-ValidationWarning "'$relPath': Version History row dated $($rowDateMatch.Groups[1].Value) is in the future -- Version History is append-only, so a wrong date here cannot be corrected cleanly later"
            break
        }
    }

    if ($isGitRepo) {
        $oldRawText = Get-GitHeadContent -RelativePath $relPath
        if ($null -ne $oldRawText) {
            $oldScanText = Remove-CodeFences -Text $oldRawText
            $oldRows = @(Get-VersionHistoryRows -Text $oldScanText)
            if (-not (Test-LinesAppendOnly -OldLines $oldRows -NewLines $rows)) {
                # The live table shrank or changed. Before calling that an edit, check
                # whether it is an archival split: rows relocated to a paired history
                # file rather than removed. Accept only if archive+live together are
                # still append-only against archive+live at HEAD -- which is exactly
                # "nothing lost, only moved", and which a genuine deletion cannot pass.
                $archivePath = Get-PairedArchivePath -FullPath $mdFile.FullName
                $archiveNowText = if (Test-Path $archivePath) { Get-Content -Path $archivePath -Raw -Encoding UTF8 } else { $null }
                $archiveOldText = Get-GitHeadContent -RelativePath (Get-RepoRelativePath -FullPath $archivePath)

                $combinedOldRows = @(Get-CombinedHistoryRows -LiveText $oldRawText -ArchiveText $archiveOldText)
                $combinedNowRows = @(Get-CombinedHistoryRows -LiveText $rawText -ArchiveText $archiveNowText)
                $isVerifiedSplit = $archiveNowText -and (Test-LinesAppendOnly -OldLines $combinedOldRows -NewLines $combinedNowRows)

                if (-not $isVerifiedSplit) {
                    Add-ValidationError "'$relPath': Version History rows changed compared to the last commit -- never edit or remove an existing row, only append (MarkdownConventions.md section 2). To shorten a long table, move old rows verbatim into a paired history file instead; relocation is permitted, removal is not"
                }
            }
        }
    }
}

# --- Index structural integrity: every file with an "## Index" section
#     should have each Index entry resolve to a real heading in the same
#     file (a stale entry -- the section it pointed to was renamed or
#     removed), and every real ## section (excluding Document Purpose and
#     Index themselves) should have a corresponding Index entry (an
#     orphan section -- added without updating the Index). This only
#     catches structural drift. Whether an Index entry's *description*
#     still accurately reflects a section that changed underneath it is a
#     judgment call no script can make -- that's what the Maintenance Pass
#     (authoring-guidelines.md section 8) is for. ---
function Get-GithubAnchorSlug {
    # Mirrors GitHub's actual heading-anchor algorithm closely enough for
    # this repo's headings: strip characters outside [a-z0-9 -], then
    # replace each individual space with a hyphen (not collapsed) -- GitHub
    # does not collapse runs of whitespace, so removing punctuation that
    # sat between two spaces ("Sources & Reference" -> "Sources  Reference")
    # legitimately produces a double hyphen ("sources--reference"), not a
    # single one. Collapsing \s+ to a single hyphen would produce a false
    # "stale Index entry" against a correct anchor in exactly this case.
    param([string]$HeadingText)
    $slug = $HeadingText.Trim().ToLowerInvariant()
    $slug = [regex]::Replace($slug, '[^\p{L}\p{Nd}\- ]', '')
    $slug = $slug.Replace(' ', '-')
    return $slug
}

foreach ($mdFile in $allMdFiles) {
    $rawText = Get-Content -Path $mdFile.FullName -Raw -Encoding UTF8
    $scanText = Remove-CodeFences -Text $rawText
    if ($scanText -notmatch '(?m)^## Index\s*$') { continue }

    $relPath = Get-RepoRelativePath -FullPath $mdFile.FullName

    $indexMatch = [regex]::Match($scanText, '(?ms)^## Index\s*\r?\n(.*?)(?:\r?\n## |\r?\n---)')
    $indexLinkAnchors = @{}
    if ($indexMatch.Success) {
        foreach ($linkMatch in [regex]::Matches($indexMatch.Groups[1].Value, '\[[^\]]+\]\(#([\p{L}\p{Nd}\-]+)\)')) {
            $indexLinkAnchors[$linkMatch.Groups[1].Value] = $true
        }
    }

    # Structural sections, exempt from the orphan direction only. All four are
    # mandated in fixed positions (authoring-guidelines.md section 3: Document Purpose,
    # Index, Executive Summary immediately after it, Version History always
    # last), so their presence is guaranteed by convention and an Index entry
    # for them carries no routing information -- the Index exists so a session
    # can pick which *content* sections to load. A house convention that
    # indexes only numbered content sections is therefore correct, not drift.
    # They stay in $realSlugs rather than being skipped outright, so a file
    # that does index them (this template's own example-domain/knowledge.md
    # indexes both Executive Summary and Version History) still has those
    # anchors resolve instead of being reported as stale entries. Indexing
    # them is optional, not wrong. Matching ignores a numeric prefix, since
    # MarkdownConventions.md numbers its own final section as
    # "## 10. Version History".
    $structuralHeadings = @("document purpose", "index", "executive summary", "version history")

    $realSlugs = @{}
    $orphanExempt = @{}
    foreach ($headingMatch in [regex]::Matches($scanText, '(?m)^## (.+?)\s*$')) {
        $headingText = $headingMatch.Groups[1].Value.Trim()
        $bareHeading = ($headingText -replace '^\d+\.\s*', '').ToLowerInvariant()
        $slug = Get-GithubAnchorSlug -HeadingText $headingText
        $realSlugs[$slug] = $headingText
        if ($structuralHeadings -contains $bareHeading) { $orphanExempt[$slug] = $true }
    }

    foreach ($anchor in $indexLinkAnchors.Keys) {
        if (-not $realSlugs.ContainsKey($anchor)) {
            Add-ValidationError "'$relPath': Index links to '#$anchor' but no section with that heading exists -- stale Index entry"
        }
    }

    foreach ($slug in $realSlugs.Keys) {
        if ($orphanExempt.ContainsKey($slug)) { continue }
        if (-not $indexLinkAnchors.ContainsKey($slug)) {
            Add-ValidationWarning "'$relPath': section '$($realSlugs[$slug])' has no corresponding Index entry -- orphan section"
        }
    }
}

# --- Conventions that were stated but never checked. Each rule below is
#     documented plainly in MarkdownConventions.md and had no enforcement
#     behind it, which is how all three decayed silently in a mature fork
#     while every session kept treating the documents as authoritative. An
#     unenforced rule does not decay to a weaker rule, it decays to zero.
#     knowledge/flow/convention-enforcement.md maps every stated convention
#     to its enforcement status and is the place to record that decision
#     when a new rule is written. ---

$statusVocabulary = @('Draft', 'Review Pending', 'Production', 'Retired')
$projectTodoStatusVocabulary = @('Active', 'Retired')

foreach ($mdFile in $allMdFiles) {
    $relPath = Get-RepoRelativePath -FullPath $mdFile.FullName
    $rawText = Get-Content -Path $mdFile.FullName -Raw -Encoding UTF8
    $scanText = Remove-CodeFences -Text $rawText

    # -- Status vocabulary (MarkdownConventions.md section 1). Project TODO.md files
    #    use a different, equally intentional vocabulary: this script's own
    #    Active/Retired project detection depends on it. Other project files
    #    are unconstrained. --
    $status = Get-HeaderStatus -Text $scanText
    if ($status) {
        $allowed = $null
        if ($relPath -match '^projects/[^/]+/TODO\.md$') {
            $allowed = $projectTodoStatusVocabulary
        } elseif ($relPath -notmatch '^projects/') {
            $allowed = $statusVocabulary
        }
        if ($allowed -and ($allowed -notcontains $status)) {
            Add-ValidationWarning "'$relPath': header Status is '$status', which is not in the vocabulary for this file type ($($allowed -join ', ')) -- MarkdownConventions.md section 1"
        }
    }

    # -- Index required over four sections (MarkdownConventions.md section 3). Scoped
    #    to the same file classes that carry a Version History, so project
    #    session logs (whose turns are ## headings, not sections) are never
    #    counted. Domain description.md is section 3's own explicit exception. --
    if ((Test-RequiresVersionHistory -RelativePath $relPath) -and ($relPath -notmatch '(^|/)description\.md$')) {
        $sectionCount = 0
        foreach ($h in [regex]::Matches($scanText, '(?m)^## (.+?)\s*$')) {
            if ($h.Groups[1].Value.Trim() -eq 'Index') { continue }
            $sectionCount++
        }
        if ($sectionCount -gt 4 -and $scanText -notmatch '(?m)^## Index\s*$') {
            Add-ValidationWarning "'$relPath' has $sectionCount sections but no '## Index' -- required over four sections (MarkdownConventions.md section 3)"
        }
    }

    # -- Start all documents at 1.0 (MarkdownConventions.md section 2). Deliberately
    #    warns only on a first row *below* 1.0, not on any first row that
    #    isn't literally 1.0: a fork that archives old Version History rows
    #    to a sibling file legitimately has a live table starting mid-
    #    sequence, and flagging that would be a false positive on correct
    #    content. Starting at 0.1 is the actual violation. --
    $vhRows = @(Get-VersionHistoryRows -Text $scanText)
    if ($vhRows.Count -gt 0) {
        $firstCell = ($vhRows[0].Trim('|') -split '\|')[0].Trim()
        $firstNum = [regex]::Match($firstCell, '^(\d+)\.(\d+)')
        if ($firstNum.Success -and ([int]$firstNum.Groups[1].Value) -lt 1) {
            Add-ValidationWarning "'$relPath': Version History starts at '$firstCell' -- start all documents at 1.0 (MarkdownConventions.md section 2)"
        }
    }
}

# --- Domain "heaviness": knowledge.md files large enough to strain the
#     Step 4 loading hierarchy (ROUTING.md) are a real cost -- a session
#     that defaults to a full-file load burns far more context than the
#     hierarchy is meant to cost. These are lagging-indicator tripwires,
#     not hard limits or errors: crossing one is a prompt to consider the
#     authoring-guidelines.md section 8 split heuristic at the next Maintenance
#     Pass. The Executive Summary gets its own, much lower threshold
#     since Step 4 Level 3 loads it on nearly every domain query -- bloat
#     there is the most expensive place for a heavy domain to hurt an
#     ordinary session. Thresholds are deliberately generous defaults;
#     tune them per instance if needed.
#
#     The warning text carries section 8's actual test rather than only citing it.
#     A comment here is invisible to whoever reads the output, and a bare number
#     with a pointer to section 8 reads as a threshold rule: a session working
#     from it may propose splitting a domain purely because it was flagged,
#     when its sections are genuinely interdependent. ---
$domainSizeLineWarnThreshold = 600
$domainIndexEntryWarnThreshold = 15
$executiveSummaryLineWarnThreshold = 20

foreach ($domainDir in $domainDirs) {
    $knowledgeFilePath = Join-Path $domainDir.FullName "knowledge.md"
    if (-not (Test-Path $knowledgeFilePath)) { continue }

    # --- A "Split assessed" declaration in description.md (authoring-guidelines.md
    #     section 3) records that someone looked at this domain and decided. Without
    #     it the two split proxies below recur on every run against a domain already
    #     judged cohesive, which is how a correct human decision gets re-litigated.
    #     A malformed line is warned about rather than ignored: it would otherwise
    #     fail to suppress while its author believed it had. ---
    $splitAssessed = $false
    $domainDescriptionPath = Join-Path $domainDir.FullName "description.md"
    if (Test-Path $domainDescriptionPath) {
        $descriptionText = Get-Content -Path $domainDescriptionPath -Raw -Encoding UTF8
        $splitDeclarationMatch = [regex]::Match($descriptionText, '(?m)^Split assessed:\s*(.+?)\s*$')
        if ($splitDeclarationMatch.Success) {
            if ($splitDeclarationMatch.Groups[1].Value -match '^\d{4}-\d{2}-\d{2}\s*,\s*\S') {
                $splitAssessed = $true
            } else {
                Add-ValidationWarning "Domain '$($domainDir.Name)/description.md': 'Split assessed' declaration is not in the required 'YYYY-MM-DD, decision' form, so it does not count as an assessment (authoring-guidelines.md section 3)"
            }
        }
    }

    $rawText = Get-Content -Path $knowledgeFilePath -Raw -Encoding UTF8
    $scanText = Remove-CodeFences -Text $rawText
    $lineCount = @($rawText -split "`r?`n").Count

    if (($lineCount -gt $domainSizeLineWarnThreshold) -and (-not $splitAssessed)) {
        Add-ValidationWarning "Domain '$($domainDir.Name)/knowledge.md' is $lineCount lines. That is a proxy, not a limit -- authoring-guidelines.md section 8 sets no size threshold. Its actual test: does a task ever need the whole document, or consistently only one part of it? A large but genuinely interdependent domain is correct as it stands."
    }

    $indexMatch = [regex]::Match($scanText, '(?ms)^## Index\s*\r?\n(.*?)(?:\r?\n## |\r?\n---)')
    if ($indexMatch.Success) {
        $entryCount = @([regex]::Matches($indexMatch.Groups[1].Value, '(?m)^\d+\.\s')).Count
        if (($entryCount -gt $domainIndexEntryWarnThreshold) -and (-not $splitAssessed)) {
            Add-ValidationWarning "Domain '$($domainDir.Name)/knowledge.md' has $entryCount Index entries. That is a proxy, not a limit -- authoring-guidelines.md section 8 asks whether two sections are ever needed by the same task, not how many sections exist."
        }
    }

    $execMatch = [regex]::Match($scanText, '(?ms)^## (?:\d+\.\s*)?Executive Summary\s*\r?\n(.*?)(?:\r?\n## |\r?\n---|\z)')
    if ($execMatch.Success) {
        $execLineCount = @($execMatch.Groups[1].Value -split "`r?`n" | Where-Object { $_.Trim() -ne "" }).Count
        if ($execLineCount -gt $executiveSummaryLineWarnThreshold) {
            Add-ValidationWarning "Domain '$($domainDir.Name)/knowledge.md' Executive Summary is $execLineCount non-blank lines -- Step 4 Level 3 loads this on nearly every query to the domain, so detail here is paid for constantly. Move anything most sessions do not need into a named section (authoring-guidelines.md section 8). The count is a proxy; judge by content, not length."
        }
    }
}

# --- Passed dates in open work.
#
#     The template actively encourages content that goes stale on a clock -- TODO
#     Open lists, and the optional Open Items / Next Actions sections in a domain
#     (authoring-guidelines.md section 3) -- and nothing ever compared any of it to
#     today. Time-blindness is the one defect class that gets strictly worse with no
#     further edits: every instance was correct when written.
#
#     Deliberately narrow, and warning-only. It looks at unchecked items only, in two
#     named places, never at general prose: a date mentioned in a paragraph is usually
#     history, while a date inside an item nobody has ticked may be a commitment.
#     Month-and-year is matched as well as ISO, because open items are often written
#     that way ("target start: May 2026"), and is only flagged once the whole month
#     has passed.
#
#     A past date alone is not enough: even with the location scoping above, most
#     past dates in open items are not deadlines. The dominant shape is a
#     date recording when an item was raised or citing a past event as context
#     ("opened 2026-01-12", "(reviewed 2026-02-03, no changes needed)", "the
#     supplier's 2026-02-20 reply left the price open"), not a deadline. So the item
#     must also state that the date was a commitment. That narrows what this finds
#     to "a stated deadline that has passed", which is the thing worth interrupting
#     someone about. The examples here are invented.
#
#     The cue list is English. A fork working in another language should extend it --
#     same kind of documented template default as $defaultBranch in the branch
#     checks, not an assumption baked in where nobody can see it. ---
$deadlineCuePattern = '(?i)\b(deadline|due|expire[sd]?|expiry|cut-?off|no later than|latest by|target|scheduled|expected|await(ing|ed)?|pending|follow-?up|re-?test|renew(al|s|ed)?|must (be )?\w+|chase|reminder)\b'
$monthNumbers = @{
    'january' = 1; 'february' = 2; 'march' = 3; 'april' = 4; 'may' = 5; 'june' = 6
    'july' = 7; 'august' = 8; 'september' = 9; 'october' = 10; 'november' = 11; 'december' = 12
}

function Get-PastDateMentions {
    param([string]$Line)
    $mentions = @()

    # A date directly after one of these is recording when something already happened
    # ("decided 2026-08-10", "corrected 2026-08-24", "as of 2026-09-04"), not stating a
    # deadline -- even when the item elsewhere contains a cue word.
    $recordingVerbPattern = '(?i)\b(decided|corrected|set|split|opened|raised|added|logged|reviewed|noted|updated|revised|agreed|confirmed|as of|since|dated|per)\s*$'

    foreach ($isoMatch in [regex]::Matches($Line, '\b\d{4}-\d{2}-\d{2}\b')) {
        if ($Line.Substring(0, $isoMatch.Index) -match $recordingVerbPattern) { continue }
        $parsed = [datetime]::MinValue
        if ([datetime]::TryParseExact($isoMatch.Value, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed) -and $parsed -lt $today) {
            $mentions += $isoMatch.Value
        }
    }
    foreach ($monthMatch in [regex]::Matches($Line, '(?i)\b(january|february|march|april|may|june|july|august|september|october|november|december)\s+(\d{4})\b')) {
        if ($Line.Substring(0, $monthMatch.Index) -match $recordingVerbPattern) { continue }
        $monthEnd = (Get-Date -Year ([int]$monthMatch.Groups[2].Value) -Month $monthNumbers[$monthMatch.Groups[1].Value.ToLower()] -Day 1).Date.AddMonths(1).AddDays(-1)
        if ($monthEnd -lt $today) { $mentions += $monthMatch.Value }
    }
    return $mentions
}

$openWorkTargets = @()
foreach ($projectDir in $projectDirs) {
    $todoPath = Join-Path $projectDir.FullName "TODO.md"
    if (Test-Path $todoPath) {
        $openWorkTargets += [PSCustomObject]@{ Path = $todoPath; SectionScoped = $false }
    }
}
foreach ($domainDir in $domainDirs) {
    foreach ($domainFileName in @("knowledge.md", "description.md")) {
        $domainFilePath = Join-Path $domainDir.FullName $domainFileName
        if (Test-Path $domainFilePath) {
            $openWorkTargets += [PSCustomObject]@{ Path = $domainFilePath; SectionScoped = $true }
        }
    }
}

foreach ($target in $openWorkTargets) {
    $targetRelPath = Get-RepoRelativePath -FullPath $target.Path
    $targetLines = (Remove-CodeFences -Text (Get-Content -Path $target.Path -Raw -Encoding UTF8)) -split "`r?`n"
    $inOpenSection = -not $target.SectionScoped

    for ($lineIndex = 0; $lineIndex -lt $targetLines.Count; $lineIndex++) {
        $line = $targetLines[$lineIndex]

        if ($target.SectionScoped -and $line -match '^#{2,3}\s') {
            $inOpenSection = ($line -match '(?i)(open items|next actions)')
            continue
        }
        if (-not $inOpenSection) { continue }

        # Unchecked checkbox anywhere; a bare bullet only inside an Open Items section,
        # where the heading has already established that the whole list is open work.
        $isOpenItem = ($line -match '^\s*[-*]\s*\[ \]') -or ($target.SectionScoped -and $line -match '^\s*[-*]\s+\S')
        if (-not $isOpenItem) { continue }
        if ($line -match '^\s*[-*]\s*\[x\]') { continue }
        if ($line -notmatch $deadlineCuePattern) { continue }

        $pastDates = @(Get-PastDateMentions -Line $line)
        if ($pastDates.Count -gt 0) {
            Add-ValidationWarning "'$targetRelPath' line $($lineIndex + 1): open item states a deadline of $($pastDates -join ', '), already passed -- close it, reschedule it, or record the outcome"
        }
    }
}

# --- Files left in incoming/ (warning only). incoming/ is git-ignored apart from
#     its .gitkeep (Architecture.md section 2), so git status cannot see what sits
#     there: this reads the filesystem, recursively, since a file dropped in a
#     subfolder is as untriaged as one at the top. Files a fork committed there
#     before adopting the ignore rule are still on disk, so they are reported too.
#     Desktop clutter the operating system writes on its own is not counted. ---
$incomingPath = Join-Path $repoRoot "incoming"
if (Test-Path -LiteralPath $incomingPath) {
    $osClutter = @('.DS_Store', 'Thumbs.db', 'desktop.ini')
    $leftovers = @(Get-ChildItem -LiteralPath $incomingPath -File -Recurse -Force -ErrorAction SilentlyContinue | Where-Object {
        $rel = Get-RepoRelativePath -FullPath $_.FullName
        ($rel -ne 'incoming/.gitkeep') -and ($osClutter -notcontains $_.Name)
    } | ForEach-Object { Get-RepoRelativePath -FullPath $_.FullName } | Sort-Object)
    if ($leftovers.Count -gt 0) {
        $shown = ($leftovers | Select-Object -First 10) -join ', '
        if ($leftovers.Count -gt 10) { $shown += (", and " + ($leftovers.Count - 10) + " more") }
        Add-ValidationWarning ("incoming/ holds " + $leftovers.Count + " file(s) not yet triaged: " + $shown + " -- move each to its real home or delete it (Architecture.md section 2). incoming/ is git-ignored, so these reach no other machine unless force-added")
    }
}

# --- PowerShell and shell scripts, and the hooks, must contain no non-ASCII characters.
#
#     WHY THIS EXISTS, because it looks like pointless pedantry and is not:
#
#     Every .ps1 in this repo is UTF-8 with no BOM. Windows PowerShell 5.1 -- the version
#     built into Windows, and the only one present on some machines -- decodes a BOM-less
#     .ps1 using the ANSI codepage, not UTF-8. An em dash then arrives as three cp1252
#     characters ending in U+201D, and PowerShell's tokenizer accepts U+201D as a string
#     delimiter. Strings terminate mid-line and the file will not parse,
#     which leaves all four mechanical layers this repo relies on -- the validator, the
#     session-start sync notice, the commit guard, the branch guard -- silently inert,
#     while the session looks normal from the inside.
#
#     A UTF-8 BOM would also fix it, and was rejected: PowerShell 7 writes -Encoding utf8
#     without a BOM by default, so a session on Linux editing one of these files strips
#     the BOM invisibly and the breakage returns on Windows only. ASCII content has no
#     invisible state to lose, so it cannot regress that way -- and this check catches it
#     if someone reintroduces a non-ASCII character by hand.
#
#     Markdown is deliberately not scanned. Prose keeps its em dashes and section signs;
#     markdown is never parsed by PowerShell. Where a script genuinely needs a non-ASCII
#     character in a pattern, write it as an escape (see the \u2014 turn-header regex
#     above), not as a literal.
#
#     Only files that PowerShell or /bin/sh runs are scanned: .ps1, .psm1, .psd1, .sh,
#     and files without an extension (the git hooks), under scripts/, .githooks/ and
#     .claude/hooks/. A fork may keep other kinds of script under scripts/, such as
#     Python, which nothing parses as PowerShell and which may genuinely need non-ASCII
#     letters in its patterns. ---
$asciiScanRoots = @((Join-Path $repoRoot "scripts"), (Join-Path $repoRoot ".githooks"), (Join-Path $repoRoot ".claude/hooks"))
$asciiScanExtensions = @('.ps1', '.psm1', '.psd1', '.sh', '')
foreach ($asciiScanRoot in $asciiScanRoots) {
    if (-not (Test-Path $asciiScanRoot)) { continue }
    foreach ($scriptFile in (Get-ChildItem -Path $asciiScanRoot -File -Recurse | Where-Object { $_.Extension -in $asciiScanExtensions })) {
        $scriptText = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($scriptFile.FullName))
        $nonAscii = [regex]::Match($scriptText, '[^\x00-\x7F]')
        if ($nonAscii.Success) {
            $lineNo = ($scriptText.Substring(0, $nonAscii.Index) -split "`n").Count
            $codePoint = "U+{0:X4}" -f [int]$nonAscii.Value[0]
            $relScriptPath = Get-RepoRelativePath -FullPath $scriptFile.FullName
            Add-ValidationError "'$relScriptPath' line $lineNo contains the non-ASCII character $codePoint -- PowerShell and shell scripts, and the hooks, must be pure ASCII or they fail to parse under Windows PowerShell 5.1 (see the rationale above this check in validate.ps1)"
        }
    }
}

# --- PowerShell files elsewhere in the repository, typically scripts a fork writes into a
#     project folder for one of its own Windows machines. The same parse failure applies
#     on that machine, so they are checked too, but as a warning: the error above exists
#     because a broken validator disables every other check, and a project script breaks
#     only itself. .git/ and temp/ are skipped. Shell scripts and other languages outside
#     the three folders are not scanned, since PowerShell never parses them. ---
$asciiScannedRootsPattern = '^(scripts|\.githooks|\.claude/hooks)/'
foreach ($scriptFile in (Get-ChildItem -Path $repoRoot -File -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.ps1', '.psm1', '.psd1') })) {
    $relScriptPath = Get-RepoRelativePath -FullPath $scriptFile.FullName
    if ($relScriptPath -match $asciiScannedRootsPattern -or $relScriptPath -match '^(\.git|temp)/') { continue }
    $scriptText = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($scriptFile.FullName))
    $nonAscii = [regex]::Match($scriptText, '[^\x00-\x7F]')
    if ($nonAscii.Success) {
        $lineNo = ($scriptText.Substring(0, $nonAscii.Index) -split "`n").Count
        $codePoint = "U+{0:X4}" -f [int]$nonAscii.Value[0]
        Add-ValidationWarning "'$relScriptPath' line $lineNo contains the non-ASCII character $codePoint -- under Windows PowerShell 5.1 this script will not parse (Architecture.md section 6, Script portability)"
    }
}

# --- Summary ---
Write-Host ""
Write-Host "Active projects: $($activeProjects.Count)"
foreach ($p in $activeProjects) {
    Write-Host "  - $p"
}

if ($retiredProjects.Count -gt 0) {
    Write-Host ""
    Write-Host "Retired projects: $($retiredProjects.Count)"
    foreach ($p in $retiredProjects) {
        Write-Host "  - $p"
    }
}

Write-Host ""
if ($ErrorCount -eq 0 -and $WarningCount -eq 0) {
    Write-Host "Validation passed - no issues found." -ForegroundColor Green
} elseif ($ErrorCount -eq 0) {
    Write-Host ("Validation passed with " + $WarningCount + " warning(s).") -ForegroundColor Yellow
} else {
    Write-Host ("Validation failed: " + $ErrorCount + " error(s), " + $WarningCount + " warning(s).") -ForegroundColor Red
    exit 1
}
