# commit-sync-test.ps1
# End-to-end self-test for scripts/commit-push.ps1 and scripts/sync-check.ps1, the
# scripts every push and every session start go through. Run it after any change to
# either, under each PowerShell they must support:
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/commit-sync-test.ps1
#   pwsh -NoProfile -File scripts/commit-sync-test.ps1
# The GitHub Action runs it under PowerShell 7 on Linux when a push changes the
# scripts, the hooks, the line-ending rules or the Action itself.
#
# Both scripts run for real, each in a child process of the PowerShell running this
# file, in throwaway clones of a small fixture. A local bare repository under the
# system temp folder stands in for GitHub; nothing touches the real remote, and
# everything is deleted afterwards.
#
# The fixture is the same in the template and in every fork, so a fork runs this
# test exactly as above. It holds only the system-layer files a sync carries
# (knowledge/flow/upstream-sync.md section 3), copied from the working tree so
# that uncommitted changes to the scripts are what gets tested, plus a minimal
# domain registry, system project and test domain that it writes itself. No
# domain, project or library file of the repository is copied, other than the
# domain and project templates, so nothing of a fork's own record leaves it.
# Errors the copied system files already carry, as a fork's own validator may
# report, are listed and tolerated: commit-push.ps1 refuses only the errors a
# push adds, and the cases rely on exactly that.
#
# git's global and system config are switched off for the whole run, and the privacy
# check gets no key and no terms, so the owner's own setup is never read. The
# identity is invented.
#
# The cases cover the validator call after a rebase under PowerShell 7, where an
# interpreter named "powershell" does not exist; errors already on the remote, which
# must not block a push that adds none; a second run after a refused push, which must
# not report success with the commit unpushed; a new repository's first commit; and,
# from a branch the remote does not have, a local default branch that has diverged,
# shares no history with the remote, or whose remote repository is gone.
#
# Exit 0 = all passed. Exit 1 = at least one failure, printed with the output.

$ErrorActionPreference = 'Continue'

$gitExe = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $gitExe) {
    $gitExe = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop\app-*\resources\app\git\cmd\git.exe" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending | Select-Object -ExpandProperty FullName -First 1
}
if (-not $gitExe -and (Test-Path "C:\Program Files\Git\cmd\git.exe")) {
    $gitExe = "C:\Program Files\Git\cmd\git.exe"
}
if (-not $gitExe) {
    Write-Host "commit-sync-test: no git executable found -- the self-test did NOT run." -ForegroundColor Yellow
    exit 1
}

$psExe = (Get-Process -Id $PID).Path
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$sourceRoot = Split-Path -Parent $PSScriptRoot

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('commit-sync-test-' + [guid]::NewGuid().ToString('N'))
$remotePath = Join-Path $tmpRoot 'remote.git'
$savedEnv = @{}
foreach ($name in @('PRIVACY_HMAC_KEY', 'PRIVACY_TERMS', 'GITHUB_ACTIONS', 'GIT_CONFIG_GLOBAL', 'GIT_CONFIG_NOSYSTEM', 'ALLOW_AI_MENTION')) {
    $savedEnv[$name] = [Environment]::GetEnvironmentVariable($name)
}

$passes = 0
$failures = 0

function Write-Utf8([string]$Path, [string]$Text) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, $utf8NoBom)
}

# git's arguments go in as an array, so that ones like -m are never read as
# PowerShell parameters.
function Invoke-Git([string]$Dir, [string[]]$Arguments) {
    $out = (& $gitExe -C $Dir @Arguments 2>&1 | ForEach-Object { "$_" }) -join "`n"
    return [PSCustomObject]@{ Code = $LASTEXITCODE; Out = $out }
}

function Get-Head([string]$Dir) {
    return (Invoke-Git $Dir @('rev-parse', '--verify', '--quiet', 'main')).Out.Trim()
}

function Set-Identity([string]$Dir) {
    Invoke-Git $Dir @('config', 'user.name', 'example-user') | Out-Null
    Invoke-Git $Dir @('config', 'user.email', '1234567+example-user@users.noreply.github.com') | Out-Null
    Invoke-Git $Dir @('config', 'commit.gpgsign', 'false') | Out-Null
}

function New-Clone([string]$Name) {
    $path = Join-Path $tmpRoot $Name
    Invoke-Git $tmpRoot @('clone', $remotePath, $path) | Out-Null
    Set-Identity $path
    return $path
}

# A commit made with plain git, the way another writer's work reaches the remote.
function Add-Commit([string]$Dir, [string]$File, [string]$Text, [string]$Message, [switch]$Push) {
    if ($File) { Write-Utf8 (Join-Path $Dir $File) $Text }
    Invoke-Git $Dir @('add', '-A') | Out-Null
    Invoke-Git $Dir @('commit', '-m', $Message) | Out-Null
    if ($Push) { Invoke-Git $Dir @('push', 'origin', 'main') | Out-Null }
}

function Update-Clone([string]$Dir) {
    Invoke-Git $Dir @('pull', '--ff-only', 'origin', 'main') | Out-Null
}

# Gives the test domain's file a wrong "domain:" field, which validate.ps1
# reports as an error naming that file.
function Set-DomainField([string]$Dir, [string]$FileName, [string]$Value) {
    $path = Join-Path $Dir "knowledge/domains/test-domain/$FileName"
    $text = [System.IO.File]::ReadAllText($path)
    $text = ([regex]'(?m)^domain: [^\r\n]*').Replace($text, "domain: $Value", 1)
    Write-Utf8 $path $text
}

function Invoke-CommitPush([string]$Dir, [string]$Message) {
    $script = Join-Path $Dir 'scripts/commit-push.ps1'
    $out = & $psExe -NoProfile -ExecutionPolicy Bypass -File $script $Message 2>&1 | ForEach-Object { "$_" } | Out-String
    return [PSCustomObject]@{ Code = $LASTEXITCODE; Out = $out }
}

# sync-check.ps1 finds its repository from the working directory, as it does when a
# session-start hook runs it.
function Invoke-SyncCheck([string]$Dir) {
    Push-Location $Dir
    try {
        $out = & $psExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Dir 'scripts/sync-check.ps1') 2>&1 | ForEach-Object { "$_" } | Out-String
        $code = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    return [PSCustomObject]@{ Code = $code; Out = $out }
}

function Assert-Result([string]$Name, $Result, [int]$ExpectCode, [string[]]$MustMatch = @(), [string[]]$MustNotMatch = @(), [string[]]$Extra = @()) {
    $problems = New-Object System.Collections.Generic.List[string]
    if ($Result.Code -ne $ExpectCode) { $problems.Add("exit code $($Result.Code), expected $ExpectCode") }
    foreach ($p in $MustMatch) { if ($Result.Out -notmatch $p) { $problems.Add("expected in output: $p") } }
    foreach ($p in $MustNotMatch) { if ($Result.Out -match $p) { $problems.Add("unexpected in output: $p") } }
    if ($Result.Out -match 'FullyQualifiedErrorId|CategoryInfo') { $problems.Add('a PowerShell error was printed') }
    foreach ($p in $Extra) { if ($p) { $problems.Add($p) } }
    if ($problems.Count -eq 0) {
        $script:passes++
        Write-Host "PASS  $Name" -ForegroundColor Green
    } else {
        $script:failures++
        Write-Host "FAIL  $Name" -ForegroundColor Red
        foreach ($p in $problems) { Write-Host "        $p" -ForegroundColor Red }
        Write-Host ($Result.Out -replace '(?m)^', '        | ')
    }
}

# Returns a problem description when the remote's main is not where it should be.
function Test-RemoteAt([string]$Expected, [string]$What) {
    $actual = Get-Head $remotePath
    if ($actual -ne $Expected) { return "remote main is $actual, expected $What ($Expected)" }
    return $null
}

# The system-layer paths a sync carries, as in knowledge/flow/upstream-sync.md
# section 3, including .gitattributes, which keeps the hooks' line endings.
$fixturePatterns = @(
    '^ROUTING\.md$', '^AGENTS\.md$', '^CLAUDE\.md$', '^Architecture\.md$', '^MarkdownConventions\.md$', '^README\.md$',
    '^\.github/copilot-instructions\.md$', '^\.github/workflows/privacy-check\.yml$',
    '^knowledge/domains/authoring-guidelines\.md$', '^knowledge/domains/_template/', '^projects/_template/',
    '^knowledge/flow/', '^scripts/', '^\.claude/', '^\.githooks/', '^\.gitignore$', '^\.gitattributes$',
    '^(ROUTING|CLAUDE|Architecture|MarkdownConventions|README)-history\.md$',
    '^\.github/copilot-instructions-history\.md$', '^knowledge/domains/authoring-guidelines-history\.md$'
)

# A markdown file with the standard header and a Version History, which is all
# validate.ps1 asks of the files written here. The em dash a turn header needs is
# written as an escape, since this file must stay ASCII.
function Get-FixtureDoc([string]$Front, [string]$Title, [string]$Status, [string]$Purpose, [string]$Body) {
    $today = (Get-Date).ToString('yyyy-MM-dd')
    $text = ''
    if ($Front) { $text += "---`n$Front`n---`n`n" }
    $text += "# $Title`n`nVersion 1.0 | $today | $Status`n`n---`n`n## Document Purpose`n`n$Purpose`n`n---`n`n"
    if ($Body) { $text += "$Body`n`n---`n`n" }
    $text += "## Version History`n`n| Version | Date | Summary |`n|---|---|---|`n| 1.0 | $today | Written by commit-sync-test. |`n"
    return $text
}

# Stages everything in a new fixture repository, with each file's executable bit
# taken from the source's index. Where file modes are not recorded, as on Windows,
# a copy loses the bit, which validate.ps1 checks on the hooks; a later git add
# keeps what the index holds.
function Add-WithModes([string]$Dir) {
    Invoke-Git $Dir @('add', '-A') | Out-Null
    foreach ($entry in (& $gitExe -C $sourceRoot ls-files -s)) {
        if ($entry -match '^100755 \S+ \d+\t(.+)$' -and (Test-Path -LiteralPath (Join-Path $Dir $Matches[1]))) {
            Invoke-Git $Dir @('update-index', '--chmod=+x', '--', $Matches[1]) | Out-Null
        }
    }
}

function New-Fixture([string]$Destination) {
    $listed = (& $gitExe -C $sourceRoot ls-files -z) -join ''
    foreach ($file in ($listed -split "`0")) {
        if (-not $file) { continue }
        if (-not ($fixturePatterns | Where-Object { $file -match $_ } | Select-Object -First 1)) { continue }
        $from = Join-Path $sourceRoot $file
        if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { continue }
        $to = Join-Path $Destination $file
        $toDir = Split-Path -Parent $to
        if (-not (Test-Path -LiteralPath $toDir)) { New-Item -ItemType Directory -Force -Path $toDir | Out-Null }
        Copy-Item -LiteralPath $from -Destination $to
    }
    $today = (Get-Date).ToString('yyyy-MM-dd')
    $dash = [string][char]0x2014
    Write-Utf8 (Join-Path $Destination 'knowledge/domains/index.md') (Get-FixtureDoc '' 'Domain Index' 'Production' 'Registry of the test fixture''s one domain.' ("## Registered Domains`n`n| Domain | Folder | Status | Covers | Last Updated | References |`n|---|---|---|---|---|---|`n| Test Domain | ``knowledge/domains/test-domain/`` | Active | The domain the cases edit | $today | None |"))
    foreach ($name in @('description.md', 'knowledge.md')) {
        Write-Utf8 (Join-Path $Destination "knowledge/domains/test-domain/$name") (Get-FixtureDoc "type: domain`ndomain: test-domain" 'Test Domain' 'Production' 'The domain the test cases edit.' '')
    }
    Write-Utf8 (Join-Path $Destination 'projects/system/TODO.md') (Get-FixtureDoc "type: project`nproject: system" 'System -- TODO' 'Active' 'The test fixture''s system project.' '')
    Write-Utf8 (Join-Path $Destination 'projects/system/session-log.md') ("---`ntype: project`nproject: system`n---`n`n# System -- Session Log`n`nProject type: General`nOpened: $today`nStatus: Active`n`n---`n`n## [Claude] $dash Turn 1 | $today`n`nThe test fixture's first turn.`n`nSTATUS: CHECKPOINT`n")
}

try {
    New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null
    $emptyConfig = Join-Path $tmpRoot 'empty.gitconfig'
    Write-Utf8 $emptyConfig ''
    [Environment]::SetEnvironmentVariable('GIT_CONFIG_GLOBAL', $emptyConfig)
    [Environment]::SetEnvironmentVariable('GIT_CONFIG_NOSYSTEM', '1')
    foreach ($name in @('PRIVACY_HMAC_KEY', 'PRIVACY_TERMS', 'GITHUB_ACTIONS', 'ALLOW_AI_MENTION')) {
        [Environment]::SetEnvironmentVariable($name, $null)
    }

    Write-Host ""
    Write-Host "commit-sync-test -- $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"
    Write-Host ""

    # --- The fixture, committed as the first commit of a stand-in
    #     remote. ---
    $seed = Join-Path $tmpRoot 'seed'
    New-Fixture $seed
    Invoke-Git $tmpRoot @('init', '-b', 'main', $seed) | Out-Null
    Set-Identity $seed
    Add-WithModes $seed
    Add-Commit $seed '' '' 'Start from the fixture'
    Invoke-Git $tmpRoot @('init', '--bare', '-b', 'main', $remotePath) | Out-Null
    Invoke-Git $seed @('remote', 'add', 'origin', $remotePath) | Out-Null
    Invoke-Git $seed @('push', 'origin', 'main') | Out-Null

    $baseline = & $psExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $seed 'scripts/validate.ps1') 2>&1 | ForEach-Object { "$_" } | Out-String
    if ($baseline -notmatch 'Validation (passed|failed)') {
        Write-Host ($baseline -replace '(?m)^', '        | ')
        throw 'validate.ps1 did not run on the fixture, so the cases would mean nothing'
    }
    if ($baseline -match '(?m)^ERROR: [^\r\n]*test-domain') {
        Write-Host ($baseline -replace '(?m)^', '        | ')
        throw 'the fixture''s own test domain does not validate, so the cases would mean nothing'
    }
    $baselineErrors = @([regex]::Matches($baseline, '(?m)^ERROR: [^\r\n]*') | ForEach-Object { $_.Value })
    if ($baselineErrors.Count -gt 0) {
        Write-Host "Errors already in the copied system files, tolerated as a fork's permanent errors are:"
        foreach ($line in $baselineErrors) { Write-Host "  $line" }
        Write-Host ""
    }

    $a = New-Clone 'writer-a'
    $b = New-Clone 'writer-b'

    # ------------------------------------------------------------- commit-push.ps1

    Write-Utf8 (Join-Path $a 'notes/note-1.md') "A first note.`n"
    $r = Invoke-CommitPush $a 'Add a first note'
    Assert-Result 'push: a clean commit with nothing to rebase is pushed' $r 0 @('Done\.') @() @(Test-RemoteAt (Get-Head $a) 'the new commit')

    Update-Clone $b
    Add-Commit $b 'notes/note-2.md' "Another writer's note.`n" 'Add a second note' -Push
    Write-Utf8 (Join-Path $a 'notes/note-3.md') "A third note.`n"
    $r = Invoke-CommitPush $a 'Add a third note'
    Assert-Result 'push: a commit that needs a rebase is rebased, validated and pushed' $r 0 @('Rebase completed cleanly', 'Done\.') @() @(Test-RemoteAt (Get-Head $a) 'the rebased commit')

    # An error another writer pushed. The append-only rules can make such an error
    # permanent, so it must not block every later push.
    Update-Clone $b
    Set-DomainField $b 'description.md' 'wrong-domain'
    Add-Commit $b '' '' 'Change a domain field' -Push
    Write-Utf8 (Join-Path $a 'notes/note-4.md') "A fourth note.`n"
    $r = Invoke-CommitPush $a 'Add a fourth note'
    Assert-Result 'push: an error already on the remote does not block a push that adds none' $r 0 @('already on origin/main', 'Done\.') @() @(Test-RemoteAt (Get-Head $a) 'the rebased commit')

    # A push that adds an error. Under PowerShell 7 this is also the test that the
    # validator runs at all: when it could not start, this push went through.
    Update-Clone $b
    Add-Commit $b 'notes/note-5.md' "A fifth note.`n" 'Add a fifth note' -Push
    $remoteBefore = Get-Head $remotePath
    Set-DomainField $a 'knowledge.md' 'other-domain'
    $r = Invoke-CommitPush $a 'Change another domain field'
    Assert-Result 'push: a push that adds an error is refused, and only the added error is listed' $r 1 @('not pushing', '\+ ERROR: [^\r\n]*knowledge\.md') @('\+ ERROR: [^\r\n]*description\.md', '(?m)^Done\.') @(Test-RemoteAt $remoteBefore 'unchanged')

    $r = Invoke-CommitPush $a 'Change another domain field'
    Assert-Result 'push: running again with nothing new still validates, and refuses again' $r 1 @('waiting to be pushed', 'not pushing') @('workspace is already clean', '(?m)^Done\.') @(Test-RemoteAt $remoteBefore 'unchanged')

    Set-DomainField $a 'knowledge.md' 'test-domain'
    $r = Invoke-CommitPush $a 'Restore the domain field'
    Assert-Result 'push: once the error is fixed, the waiting commit and the fix are pushed' $r 0 @('Done\.') @() @(Test-RemoteAt (Get-Head $a) 'both commits')

    Add-Commit $a 'notes/note-6.md' "A sixth note.`n" 'Add a sixth note'
    $r = Invoke-CommitPush $a 'Push the waiting note'
    Assert-Result 'push: a commit made earlier and never pushed is pushed by a run with nothing new' $r 0 @('waiting to be pushed', 'Done\.') @() @(Test-RemoteAt (Get-Head $a) 'the waiting commit')

    $remoteBefore = Get-Head $remotePath
    $r = Invoke-CommitPush $a 'Nothing to say'
    Assert-Result 'push: with nothing to commit and nothing waiting, it exits 0 and pushes nothing' $r 0 @('Nothing to commit') @() @(Test-RemoteAt $remoteBefore 'unchanged')

    # A repository's very first commit: no HEAD yet, and an empty remote. This is how a
    # repository starts when the template is copied rather than forked.
    $fresh = Join-Path $tmpRoot 'fresh-start'
    $freshRemote = Join-Path $tmpRoot 'fresh-remote.git'
    New-Fixture $fresh
    Invoke-Git $tmpRoot @('init', '-b', 'main', $fresh) | Out-Null
    Set-Identity $fresh
    Add-WithModes $fresh
    Invoke-Git $tmpRoot @('init', '--bare', '-b', 'main', $freshRemote) | Out-Null
    Invoke-Git $fresh @('remote', 'add', 'origin', $freshRemote) | Out-Null
    $r = Invoke-CommitPush $fresh 'Start a new repository'
    $freshProblem = $null
    $freshHead = Get-Head $fresh
    if (-not $freshHead -or (Get-Head $freshRemote) -ne $freshHead) {
        $freshProblem = 'the first commit did not reach the remote'
    } elseif ((Invoke-Git $freshRemote @('rev-list', '--count', 'main')).Out.Trim() -ne '1') {
        $freshProblem = 'the remote does not hold exactly one commit'
    }
    Assert-Result 'push: a new repository''s first commit is made and pushed' $r 0 @('Done\.') @() @($freshProblem)

    # -------------------------------------------------------------- sync-check.ps1

    $c = New-Clone 'session-c'
    $r = Invoke-SyncCheck $c
    Assert-Result 'sync: an up-to-date clone on main says so' $r 0 @('up to date with origin/main') @('DIVERGED', 'SHARES NO HISTORY', 'NOT FOUND')

    Update-Clone $b
    Add-Commit $b 'notes/note-7.md' "A seventh note.`n" 'Add a seventh note' -Push
    $r = Invoke-SyncCheck $c
    $notForwarded = $null
    if ((Get-Head $c) -ne (Get-Head $remotePath)) { $notForwarded = 'the clone was not fast-forwarded' }
    Assert-Result 'sync: a clean clone behind on main is fast-forwarded' $r 0 @('fast-forwarded') @() @($notForwarded)

    # A hosted session starts on a branch the remote does not have. Fetching only that
    # branch would check nothing at all.
    $d = New-Clone 'session-d'
    Add-Commit $d 'notes/local-d.md' "Local work.`n" 'Add local work'
    Add-Commit $b 'notes/note-8.md' "An eighth note.`n" 'Add an eighth note' -Push
    Invoke-Git $d @('checkout', '-b', 'session-branch') | Out-Null
    $r = Invoke-SyncCheck $d
    Assert-Result 'sync: from a branch the remote lacks, a diverged local main is reported' $r 0 @("LOCAL 'main' HAS DIVERGED") @('skipping', 'SHARES NO HISTORY')

    $e = New-Clone 'session-e'
    Add-Commit $e 'notes/local-e.md' "Local work.`n" 'Add local work'
    Invoke-Git $e @('checkout', '-b', 'session-branch') | Out-Null
    $r = Invoke-SyncCheck $e
    Assert-Result 'sync: from such a branch, a local main that is only ahead is not reported' $r 0 @("checked 'main' only") @('DIVERGED', 'SHARES NO HISTORY', 'NOT FOUND', 'skipping')

    # The remote repository replaced by one with a different history, as when a
    # repository is rebuilt.
    Remove-Item -LiteralPath $remotePath -Recurse -Force
    $other = Join-Path $tmpRoot 'other-seed'
    Invoke-Git $tmpRoot @('init', '-b', 'main', $other) | Out-Null
    Set-Identity $other
    Add-Commit $other 'README.md' "A different history.`n" 'Start a different history'
    Invoke-Git $tmpRoot @('init', '--bare', '-b', 'main', $remotePath) | Out-Null
    Invoke-Git $other @('push', $remotePath, 'main') | Out-Null
    $r = Invoke-SyncCheck $e
    Assert-Result 'sync: from a branch, a remote with a different history is reported' $r 0 @('SHARES NO HISTORY') @('skipping')
    $r = Invoke-SyncCheck $c
    Assert-Result 'sync: on main, a remote with a different history is reported' $r 0 @('SHARES NO HISTORY') @('fast-forwarded', 'skipping')

    Remove-Item -LiteralPath $remotePath -Recurse -Force
    $r = Invoke-SyncCheck $c
    Assert-Result 'sync: a remote repository that no longer exists is reported, not skipped' $r 0 @('REMOTE REPOSITORY WAS NOT FOUND') @('skipping')
} catch {
    $failures++
    Write-Host "commit-sync-test: stopped -- $($_.Exception.Message)" -ForegroundColor Red
} finally {
    foreach ($name in $savedEnv.Keys) {
        [Environment]::SetEnvironmentVariable($name, $savedEnv[$name])
    }
    if (Test-Path -LiteralPath $tmpRoot) {
        Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
if ($failures -eq 0) {
    Write-Host "commit-sync-test: all $passes passed." -ForegroundColor Green
    exit 0
}
Write-Host "commit-sync-test: $failures of $($passes + $failures) failed." -ForegroundColor Red
exit 1
